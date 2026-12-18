use serde::Deserialize;
use sha2::Digest;
use std::{
    collections::{HashMap, HashSet},
    ffi::{c_char, CStr, CString},
    fs::{self, File},
    io::{self, Read},
    path::{Component, Path},
    sync::atomic::{AtomicBool, Ordering},
};
use tempfile::NamedTempFile;

pub(crate) unsafe fn string(p: *const c_char) -> Option<String> {
    if p.is_null() {
        return None;
    }
    CStr::from_ptr(p).to_str().ok().map(str::to_owned)
}
fn digest<D: Digest + Default>(mut file: File) -> io::Result<String> {
    let mut buf = [0; 32768];
    let mut d = D::default();
    loop {
        let n = file.read(&mut buf)?;
        if n == 0 {
            break;
        }
        d.update(&buf[..n]);
    }
    use std::fmt::Write;
    let mut hex = String::new();
    for b in d.finalize() {
        let _ = write!(hex, "{b:02x}");
    }
    Ok(hex)
}
pub(crate) fn verify(path: &Path, hash: &str) -> bool {
    let Ok(file) = File::open(path) else {
        return false;
    };
    match hash.len() {
        40 => digest::<sha1::Sha1>(file),
        64 => digest::<sha2::Sha256>(file),
        _ => return false,
    }
    .is_ok_and(|s| s.eq_ignore_ascii_case(hash))
}
/// Worker only. Both arguments are borrowed NUL-terminated UTF-8.
#[no_mangle]
pub unsafe extern "C" fn am_verify(path: *const c_char, hash: *const c_char) -> bool {
    let (Some(p), Some(h)) = (string(path), string(hash)) else {
        return false;
    };
    verify(Path::new(&p), &h)
}
#[derive(Deserialize)]
struct Asset {
    hash: String,
    size: u64,
}
#[derive(Deserialize)]
struct Index {
    objects: HashMap<String, Asset>,
    #[serde(default)]
    map_to_resources: bool,
}
pub type AmFetch = extern "C" fn(usize, *const c_char, *const c_char) -> bool;
pub type AmProgress = extern "C" fn(usize, usize, usize) -> bool;

pub(crate) fn fetch_file(fetch: AmFetch, ctx: usize, url: &str, path: &Path) -> bool {
    let (Ok(url), Ok(path)) = (
        CString::new(url),
        CString::new(path.as_os_str().as_encoded_bytes()),
    ) else {
        return false;
    };
    fetch(ctx, url.as_ptr(), path.as_ptr())
}
pub(crate) fn safe_path(path: &Path) -> bool {
    path.components()
        .all(|p| matches!(p, Component::Normal(_) | Component::CurDir))
}
fn assets(
    index: &Path,
    root: &Path,
    ctx: usize,
    fetch: AmFetch,
    progress: AmProgress,
    check: bool,
) -> io::Result<()> {
    let index: Index = serde_json::from_slice(&fs::read(index)?)?;
    let root = root.canonicalize()?;
    let mut seen = HashSet::new();
    let mut jobs = Vec::new();
    for (name, a) in index.objects {
        if a.hash.len() != 40
            || !a.hash.bytes().all(|c| c.is_ascii_hexdigit())
            || !safe_path(Path::new(&name))
            || name.is_empty()
        {
            return Err(io::ErrorKind::InvalidData.into());
        }
        let key = format!("{}/{}", &a.hash[..2], a.hash);
        let dest = if index.map_to_resources {
            root.join("resources").join(&name)
        } else {
            root.join("assets/objects").join(&key)
        };
        // Legacy resources use manifest names. Refuse links in the path
        // before creating directories or removing an excluded icon.
        let mut parent = dest.parent();
        while let Some(dir) = parent {
            if dir == root {
                break;
            }
            if dir.is_symlink() {
                return Err(io::ErrorKind::PermissionDenied.into());
            }
            parent = dir.parent();
        }
        if dest.is_symlink() {
            return Err(io::ErrorKind::PermissionDenied.into());
        }
        if name.ends_with("/minecraft.icns") {
            let _ = fs::remove_file(dest);
            continue;
        }
        if seen.insert(dest.clone()) {
            jobs.push((dest, key, a));
        }
    }
    let stop = AtomicBool::new(false);
    let next = std::sync::atomic::AtomicUsize::new(0);
    let done = std::sync::atomic::AtomicUsize::new(0);
    let worker = || -> io::Result<()> {
        while !stop.load(Ordering::Relaxed) {
            let Some((dest, key, a)) = jobs.get(next.fetch_add(1, Ordering::Relaxed)) else {
                break;
            };
            if !progress(ctx, done.load(Ordering::Relaxed), jobs.len()) {
                return Err(io::ErrorKind::Interrupted.into());
            }
            if !dest.is_file() || (check && !verify(dest, &a.hash)) {
                let parent = dest.parent().ok_or(io::ErrorKind::InvalidInput)?;
                fs::create_dir_all(parent)?;
                let tmp = NamedTempFile::new_in(parent)?;
                let url = format!("https://resources.download.minecraft.net/{key}");
                if !fetch_file(fetch, ctx, &url, tmp.path())
                    || tmp.path().metadata()?.len() != a.size
                    || !verify(tmp.path(), &a.hash)
                {
                    return Err(io::ErrorKind::InvalidData.into());
                }
                tmp.persist(dest)?;
            }
            done.fetch_add(1, Ordering::Relaxed);
        }
        Ok(())
    };
    std::thread::scope(|scope| -> io::Result<()> {
        let mut handles = Vec::new();
        for _ in 0..4.min(jobs.len()) {
            handles.push(std::thread::Builder::new().spawn_scoped(scope, || {
                if worker().is_err() {
                    stop.store(true, Ordering::Relaxed)
                }
            })?);
        }
        for h in handles {
            if h.join().is_err() {
                return Err(io::Error::other("asset worker failed"));
            }
        }
        Ok(())
    })?;
    if stop.load(Ordering::Relaxed) {
        return Err(io::Error::other("asset transfer failed"));
    }
    Ok(())
}
/// Blocking worker API. Callbacks may run concurrently, never outlive this call,
/// and must not retain borrowed strings. Fetch writes to an existing empty file.
#[no_mangle]
pub unsafe extern "C" fn am_assets(
    index: *const c_char,
    root: *const c_char,
    ctx: usize,
    fetch: AmFetch,
    progress: AmProgress,
    check: bool,
) -> bool {
    let (Some(i), Some(r)) = (string(index), string(root)) else {
        return false;
    };
    assets(Path::new(&i), Path::new(&r), ctx, fetch, progress, check).is_ok()
}
#[cfg(test)]
mod tests {
    use super::*;
    extern "C" fn fetch(_: usize, _: *const c_char, p: *const c_char) -> bool {
        fs::write(unsafe { string(p) }.unwrap(), "abc").is_ok()
    }
    extern "C" fn progress(_: usize, _: usize, _: usize) -> bool {
        true
    }
    #[test]
    fn transfers() {
        let root = tempfile::tempdir().unwrap();
        let r = root.path();
        let i = r.join("index");
        let hash = "a9993e364706816aba3e25717850c26c9cd0d89d";
        let run = |name: &str, sha: &str| {
            fs::write(&i,serde_json::json!({"map_to_resources":true,"objects":{(name):{"size":3,"hash":sha}}}).to_string()).unwrap();
            assets(&i, r, 0, fetch, progress, true)
        };
        run("test", hash).unwrap();
        assert!(run("../out", hash).is_err());
        #[cfg(unix)]
        {
            std::os::unix::fs::symlink(r, r.join("resources/link")).unwrap();
            assert!(run("link/out", hash).is_err());
            assert!(!r.join("out").exists());
        }
        assert!(run("test", &"0".repeat(40)).is_err());
        assert!(verify(
            &r.join("resources/test"),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        ));
    }
}

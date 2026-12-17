use crate::assets::{fetch_file, safe_path, string, verify, AmFetch};
use std::{
    ffi::c_char,
    fs::{self, File},
    io::{self, BufReader},
    path::Path,
};

fn pin(major: u32) -> Option<&'static str> {
    Some(match major {
        8 => "d39b627dfd96ef0224da3f36641c127da875c801a06ad4beceef02bd38807c59",
        17 => "75e19f724afb6ffc86635fcbccc43e1e8b7345f0794261c745b16678561fe76f",
        21 => "64043966e5e67e47bd244bb1e27f52367895674699f46693703ebd9a120b73fa",
        25 => "3686cc278ff2d394b13cc449907259596451829bab0187786264c598dd6bd888",
        _ => return None,
    })
}
fn unpack(archive: &Path, dir: &Path, major: u32) -> io::Result<()> {
    if !verify(archive, pin(major).ok_or(io::ErrorKind::InvalidInput)?) {
        return Err(io::ErrorKind::InvalidData.into());
    }
    let mut zip = zip::ZipArchive::new(File::open(archive)?)?;
    let xz = zip.by_index(0)?;
    if !xz.name().ends_with(".tar.xz") {
        return Err(io::ErrorKind::InvalidData.into());
    }
    let mut tar = tar::Archive::new(lzma_rust2::XzReader::new(BufReader::new(xz), false));
    for item in tar.entries()? {
        let mut e = item?;
        if !safe_path(&e.path()?) {
            return Err(io::ErrorKind::InvalidData.into());
        }
        let ty = e.header().entry_type();
        if (ty.is_file() || ty.is_dir()) && !e.unpack_in(dir)? {
            return Err(io::ErrorKind::InvalidData.into());
        }
    }
    let release = fs::read_to_string(dir.join("release"))?;
    let version = if major == 8 {
        "1.8".to_owned()
    } else {
        major.to_string()
    };
    let jli = if major == 8 {
        "lib/jli/libjli.dylib"
    } else {
        "lib/libjli.dylib"
    };
    if !release.contains("OS_NAME=\"Darwin\"")
        || !release.contains("OS_ARCH=\"aarch64\"")
        || !release.contains(&format!("JAVA_VERSION=\"{version}."))
        || !dir.join(jli).is_file()
        || !dir.join("lib/server/libjvm.dylib").is_file()
    {
        return Err(io::ErrorKind::InvalidData.into());
    }
    Ok(())
}
fn install(root: &Path, major: u32, fetch: AmFetch) -> io::Result<()> {
    let dest = root.join(format!("azalea-java-{major}"));
    if dest.exists() || pin(major).is_none() {
        return Err(io::ErrorKind::InvalidInput.into());
    }
    fs::create_dir_all(root)?;
    let stage = tempfile::Builder::new()
        .prefix(".azalea-")
        .tempdir_in(root)?;
    let file = stage.path().join("runtime.zip");
    File::create(&file)?;
    if !fetch_file(
        fetch,
        0,
        &format!("https://assets.angelauramc.dev/openjdk/ios-arm64/jre{major}-ios-aarch64.zip"),
        &file,
    ) {
        return Err(io::Error::other("download failed"));
    }
    let dir = stage.path().join("home");
    fs::create_dir(&dir)?;
    unpack(&file, &dir, major)?;
    fs::rename(dir, dest)
}
/// Background worker only. Root is borrowed for this call.
#[no_mangle]
pub unsafe extern "C" fn am_install_java(root: *const c_char, major: u32, fetch: AmFetch) -> bool {
    string(root).is_some_and(|p| install(Path::new(&p), major, fetch).is_ok())
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn reject_corruption() {
        let t = tempfile::tempdir().unwrap();
        let file = t.path().join("invalid");
        fs::write(&file, "bad").unwrap();
        assert!(unpack(&file, t.path(), 21).is_err());
    }
    #[test]
    #[ignore = "requires the four downloaded JRE ZIPs in AM_JRE_FIXTURES"]
    fn archives() {
        let path = std::env::var("AM_JRE_FIXTURES").unwrap();
        for major in [8, 17, 21, 25] {
            let dir = tempfile::tempdir().unwrap();
            unpack(
                &Path::new(&path).join(format!("{major}.zip")),
                dir.path(),
                major,
            )
            .unwrap();
        }
    }
}

"""Assemble a separate iOS LWJGL for modern games without desktop natives."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import shutil
import subprocess
import sys
from zipfile import ZipFile, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / "Natives/build/lwjgl341"
SOURCE = "herbrine8403/Amethyst-iOS-MyRemastered/76baae8bb3bd2bef1cd8a92428bfadd0ecfd0fca"
SHADERC = "herbrine8403/Amethyst-iOS-MyRemastered/c8fca92d944caad95415cf056d00a8c11811b669"
RAW = "https://raw.githubusercontent.com/"


def download(entry):
    expected, path = entry
    dest = CACHE / Path(path).name
    url = RAW + SOURCE + "/" + path
    if dest.name == "libshaderc.dylib":
        url = RAW + SHADERC + "/" + path
    if path == "LICENSE.txt":
        url = RAW + "libsdl-org/SDL/release-3.4.0/" + path

    def valid():
        return dest.is_file() and subprocess.check_output(
            ["git", "hash-object", "--no-filters", str(dest)], text=True).strip() == expected

    if not valid():
        subprocess.run(["curl", "-fsSL", "--retry", "4", "--max-time", "100",
                        "-o", str(dest), url], check=True)
    if not valid():
        raise ValueError("Wrong Git blob for " + path)
    return dest


def bind_mouse(classes):
    # Change only complete UTF8 function names in LWJGL's two loader tables.
    for group, names in {
        "SDLEvents": ("PollEvent", "PeepEvents", "WaitEvent", "WaitEventTimeout"),
        "SDLKeyboard": ("GetKeyboardState", "GetModState"),
        "SDLMouse": ("GetMouseState", "GetGlobalMouseState", "GetMouseFocus"),
    }.items():
        path = f"org/lwjgl/sdl/{group}$Functions.class"
        data = classes[path]
        for name in names:
            symbol = ("SDL_" + name).encode()
            header = b"\x01" + len(symbol).to_bytes(2, "big")
            if data.count(header + symbol) != 1:
                raise ValueError(f"Missing unique LWJGL symbol {name}")
            data = data.replace(header + symbol, header + b"AZL_" + name.encode())
        classes[path] = data


def bundle(app):
    entries = [line.split() for line in Path(__file__).with_name("lwjgl341.lock").read_text().splitlines()]
    entries.append(("23abb73f2b67d1f5b5b9b4d6c949654d525173bb", "LICENSE.txt"))
    CACHE.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(max_workers=4) as pool:
        files = list(pool.map(download, entries))

    spirv = ROOT / "Natives/build/spirv-tools-ios"
    files.append(spirv / "libSPIRVTools.dylib")
    libs = app / "libs"
    natives = app / "Frameworks" / "lwjgl-341"
    natives.mkdir(exist_ok=True)
    for file in files:
        if file.suffix == ".dylib":
            target = natives / file.name
            shutil.copyfile(file, target)
            subprocess.run(["ldid", "-S", str(target)], check=True)
            subprocess.run(["otool", "-L", str(target)], check=True)

    # Use the port's bindings, then overlay Azalea's compiled iOS GLFW/input bridge.
    # Do not merge a second copy of the legacy org.lwjgl.system classes.
    classes = {}
    for file in files:
        if file.suffix != ".jar":
            continue
        with ZipFile(file) as jar:
            for name in jar.namelist():
                if name.endswith(".class") and not name.startswith("META-INF/") and name != "module-info.class":
                    classes[name] = jar.read(name)
    subprocess.run(["bash", str(ROOT / "ci/build_input.sh"), str(natives), str(ROOT)], check=True)
    bind_mouse(classes)
    bridge = ROOT / "JavaApp/build/lwjgl"
    for file in bridge.rglob("*.class"):
        classes[file.relative_to(bridge).as_posix()] = file.read_bytes()
    for version in ("333", "341"):
        (libs / ("lwjgl-" + version)).mkdir(exist_ok=True)
    (libs / "lwjgl.jar").replace(libs / "lwjgl-333/lwjgl.jar")
    with ZipFile(libs / "lwjgl-341/lwjgl.jar", "w", ZIP_DEFLATED) as jar:
        for name in sorted(classes):
            jar.writestr(name, classes[name])

    (app / "LWJGL-Notices.txt").write_text(
        "iOS LWJGL and SDL3 binaries from https://github.com/" + SOURCE.rsplit("/", 1)[0]
        + "/tree/" + SOURCE.split("/")[-1] + "\n"
        + "Shaderc from https://github.com/" + SHADERC.rsplit("/", 1)[0]
        + "/tree/" + SHADERC.split("/")[-1] + "\n"
        "Azalea adds its iOS GLFW bridge. See also GPLv3 below.\n\n"
        + "\n\n".join(p.read_text() for p in [CACHE / "LICENSE.md", CACHE / "LICENSE.txt", spirv / "SPIRV-Licenses.txt", ROOT / "LICENSE"]))


if __name__ == "__main__":
    bundle(Path(sys.argv[1]))

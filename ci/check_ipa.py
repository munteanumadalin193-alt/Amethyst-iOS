"""Check the full SideStore package before uploading it."""
import plistlib
import sys
from zipfile import ZipFile


def validate(path):
    with ZipFile(path) as archive:
        bad = archive.testzip()
        if bad:
            raise ValueError(f"Corrupt IPA entry: {bad}")
        root = "Payload/AngelAuraAmethyst.app/"
        info = plistlib.loads(archive.read(root + "Info.plist"))
        if info["CFBundleIdentifier"] != "dev.munteanu.azalea" or info["CFBundleDisplayName"] != "Azalea":
            raise ValueError("Unexpected app identity")
        executable = archive.read(root + info["CFBundleExecutable"])
        if b"AzaleaHomeViewController" not in executable:
            raise ValueError("Home screen missing from launcher binary")
        required = [info["CFBundleExecutable"], "libs/launcher.jar", "libs/lwjgl.jar",
                    "Frameworks/libmobileglues.dylib"]
        for version in (8, 17, 21, 25):
            runtime = f"java_runtimes/java-{version}-openjdk/"
            required.extend([runtime + "release", runtime + "lib/libawt_xawt.dylib"])
            if not any(name.startswith(root + runtime) and name.endswith("/libjvm.dylib")
                       and archive.getinfo(name).file_size for name in archive.namelist()):
                raise ValueError(f"Missing Java {version} VM")
        for item in required:
            if archive.getinfo(root + item).file_size == 0:
                raise ValueError(f"Empty entry: {item}")
        print("Verified", info["CFBundleIdentifier"], "with Java 8, 17, 21 and 25")


if __name__ == "__main__":
    validate(sys.argv[1])

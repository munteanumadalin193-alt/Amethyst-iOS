"""Check the full SideStore package before uploading it."""
import plistlib
import struct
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
        for flag in (b"-Djna.boot.library.path=", b"-Djna.noclasspath=true"):
            if flag not in executable:
                raise ValueError("Missing JNA startup configuration")
        dispatch = archive.read(root + "Frameworks/libjnidispatch.dylib")
        magic, cpu, _, kind, ncmds = struct.unpack_from("<5I", dispatch)
        if (magic, cpu, kind) != (0xFEEDFACF, 0x0100000C, 6):
            raise ValueError("JNA must be an ARM64 dylib")
        offset, signed, ios = 32, False, False
        for _ in range(ncmds):
            cmd, size = struct.unpack_from("<II", dispatch, offset)
            if cmd == 0x32:
                ios = struct.unpack_from("<I", dispatch, offset + 8)[0] == 2
            if cmd == 0x1D:
                start, length = struct.unpack_from("<II", dispatch, offset + 8)
                signed = start + length <= len(dispatch) and length > 0
            offset += size
        if not (ios and signed):
            raise ValueError("JNA requires an iPhoneOS target and a code signature")
        print("Verified ARM64 iOS JNA dispatcher with signature data")
        required = [info["CFBundleExecutable"], "libs/launcher.jar", "libs/lwjgl-333/lwjgl.jar",
                    "libs/lwjgl-341/lwjgl.jar", "LWJGL-Notices.txt",
                    "Frameworks/libspirv-cross-c-shared.0.dylib",
                    "Frameworks/libmobileglues.dylib", "JNA-Licenses.txt"]
        for lib in ("libSDL3", "liblwjgl", "liblwjgl_stb", "liblwjgl_spng"):
            name = root + "Frameworks/lwjgl-341/" + lib + ".dylib"
            data = archive.read(name)
            magic, cpu, _, kind, count = struct.unpack_from("<5I", data)
            if (magic, cpu, kind) != (0xFEEDFACF, 0x0100000C, 6):
                raise ValueError(f"Expected ARM64 dylib: {lib}")
            offset, ios, signed = 32, False, False
            for _ in range(count):
                cmd, size = struct.unpack_from("<II", data, offset)
                if cmd == 0x32:
                    ios = struct.unpack_from("<I", data, offset + 8)[0] == 2
                elif cmd == 0x25:
                    ios = True
                elif cmd == 0x1D:
                    start, length = struct.unpack_from("<II", data, offset + 8)
                    signed = start + length <= len(data) and length > 0
                offset += size
            if not (ios and signed):
                raise ValueError(f"Expected signed iPhoneOS library: {lib}")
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

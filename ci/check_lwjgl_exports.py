"""Compare the function names required by LWJGL to the exported iOS symbols."""
from pathlib import Path
import re
import subprocess
import sys
from zipfile import ZipFile


def check(app):
    libraries = app / "Frameworks"
    modern = libraries / "lwjgl-341"
    with ZipFile(app / "libs/lwjgl-341/lwjgl.jar") as jar:
        for binding, dylib, prefix in [
            ("util/spvc/Spvc", libraries / "libspirv-cross-c-shared.0.dylib", "spvc_"),
            ("util/shaderc/Shaderc", modern / "libshaderc.dylib", "shaderc_"),
            ("util/shaderc/SPV", modern / "libSPIRVTools.dylib", "spv"),
            ("sdl/SDLPlatform", modern / "libSDL3.dylib", "SDL_"),
            ("sdl/SDLVersion", modern / "libSDL3.dylib", "SDL_"),
            ("sdl/SDLInit", modern / "libSDL3.dylib", "SDL_"),
            ("sdl/SDLVideo", modern / "libSDL3.dylib", "SDL_"),
        ]:
            clazz = jar.read(f"org/lwjgl/{binding}$Functions.class")
            required = set(re.findall(prefix.encode() + rb"[A-Za-z0-9_]+", clazz))
            symbols = subprocess.check_output(["nm", "-gUj", str(dylib)])
            provided = {s[1:] for s in symbols.splitlines() if s.startswith(b"_")}
            if not required or required - provided:
                raise ValueError(f"Check {binding} against {dylib.name}: {sorted(required - provided)}")
            print(f"Verified {binding} with {len(required)} iOS functions")


if __name__ == "__main__":
    check(Path(sys.argv[1]))

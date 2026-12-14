#!/bin/bash
# build.sh - Homeworld (Relic, 1999) through Gardens of Kadesh, the HomeworldSDL fork, for the MiSTer,
# drawing with the Pinedra GPU through the ports' runtime. Builds in the pinedra-arm docker image (the
# build container), on the build server, after the runtime has been built in the same WORKDIR:
#
#     ports/homeworld/build.sh WORKDIR
#
# The engine is Gardens of Kadesh at commit 0b843e9a (2026-11-26), from gitlab.com, under Relic's
# source licence (REULA, non-commercial) with MIT on top for contributed code. It builds with meson, which
# the container has not: meson's source release and ninja, built from its source in the container, both
# pinned by SHA-256 and kept in WORKDIR. Without movies (FFmpeg) and X11. The patches, one concern each:
#   gl14-mipmaps     mipmaps with GL 1.4's GL_GENERATE_MIPMAP (the driver has no glGenerateMipmap)
#   x11-optional     X11 an option (off here), its lock-key events only on an X11 window
#   kas2c-cross      the mission-script compiler, a tool of the build machine, takes only SDL's headers
#   particles-fbo    effects' alternate textures read back through an FBO (no glGetTexImage in the driver)
#   pinedra-modes    640 x 480, 800 x 600 and 1024 x 768 in the video menu on the "pinedra" SDL driver
#   perf-log         HW_PERF_LOG=N: frame rate, frame times and the fleet's size in the log every N s
#   stream-sleep     the speech and music stream thread sleeps 5 ms a pass (it spun: a fifth of a core)
#   gamepad          an SDL game controller as the cursor, camera, clicks and hotkeys (HW_PAD=0 off)
#   ship-arrays      ships drawn as vertex arrays, one glDrawArrays a material run (was 5 calls a vertex)
#   loading-screen   the loading screen drawn whole every frame (it went black in places otherwise)
#   widescreen       848 x 480 and 960 x 540 (16:9) and 960 x 600 (16:10) as well, /848x480 /960x540 /960x600
#
# Out: WORKDIR/homeworld-mister/ with run.sh, VERSION, homeworld and the upstream's licence files. The
# game data (Homeworld.big, Update.big, HW_Comp.vce, HW_Music.wxd: the English game, patched to 1.05)
# go into its data folder on the device.
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1"
W=$(cd "$1" && pwd)
[ -f "$W/runtime/lib/libGL.so.1" ] || { echo "no runtime in $W: the top-level build.sh puts it there (./build.sh WORKDIR TITLE)"; exit 1; }

GOK_PIN=0b843e9a64b59d294063b809e218948ebd71cb66
MESON=meson-1.11.2 MESON_SHA256=698feae069cef3ecd4d7aaf281d7df359bdfcf555a9a1564383d3b913fa8a736
NINJA=ninja-1.12.1 NINJA_SHA256=821bdff48a3f683bc4bb3b6f0b5fe7b2d647cf65d52aeb63328c91a6c6df285a
PATCHES="gl14-mipmaps x11-optional kas2c-cross particles-fbo pinedra-modes perf-log stream-sleep gamepad
         ship-arrays loading-screen widescreen"

# the build tools, their sources checked
get() {     # get FILE URL SHA256
    if [ ! -f "$W/$1" ]; then
        curl -fsSL -m 600 -o "$W/$1.part" "$2"
        mv "$W/$1.part" "$W/$1"
    fi
    echo "$3  $W/$1" | sha256sum -c --quiet || { echo "build.sh: $1 is not the file the recipe pins"; exit 1; }
}
get "$MESON.tar.gz" "https://github.com/mesonbuild/meson/releases/download/${MESON#meson-}/$MESON.tar.gz" "$MESON_SHA256"
get "$NINJA.tar.gz" "https://github.com/ninja-build/ninja/archive/refs/tags/v${NINJA#ninja-}.tar.gz" "$NINJA_SHA256"
[ -d "$W/$MESON" ] || tar xzf "$W/$MESON.tar.gz" -C "$W"
[ -d "$W/$NINJA" ] || tar xzf "$W/$NINJA.tar.gz" -C "$W"

# the engine at its pinned commit, with the patches
if [ ! -d "$W/gardens-of-kadesh" ]; then
    git -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=60 clone -q --filter=blob:none \
        https://gitlab.com/gardens-of-kadesh/gardens-of-kadesh.git "$W/gardens-of-kadesh"
fi
(cd "$W/gardens-of-kadesh" && git checkout -q -- . && git clean -qfd && git checkout -q "$GOK_PIN" &&
    for p in $PATCHES; do git apply "$HERE/homeworld-$p.patch"; done)

# meson's view of the runtime: its SDL2's pkg-config file, and one for its libGL (the bundle has none)
mkdir -p "$W/homeworld-pkgconfig"
cat > "$W/homeworld-pkgconfig/gl.pc" << 'EOF'
prefix=/w/runtime
libdir=${prefix}/lib
includedir=${prefix}/include

Name: gl
Description: the Pinedra driver's OpenGL (the runtime's libGL.so.1)
Version: 1.4
Libs: -L${libdir} -lGL
Cflags: -I${includedir}
EOF

docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$W:/w" -v "$HERE:/recipe:ro" -w /w pinedra-arm bash -e -c "
[ -x /w/$NINJA/ninja ] || (cd /w/$NINJA && python3 configure.py --bootstrap > /dev/null)
export PATH=/w/$NINJA:\$PATH
[ -f /w/homeworld-build/build.ninja ] ||
    python3 /w/$MESON/meson.py setup --cross-file /recipe/armhf.ini /w/homeworld-build /w/gardens-of-kadesh
python3 /w/$MESON/meson.py compile -C /w/homeworld-build homeworld
arm-linux-gnueabihf-strip -o /w/homeworld-build/homeworld.stripped /w/homeworld-build/homeworld
"

rm -rf "$W/homeworld-mister" && mkdir -p "$W/homeworld-mister"
cp "$W/homeworld-build/homeworld.stripped" "$W/homeworld-mister/homeworld"
cp "$HERE/run.sh" "$HERE/VERSION" "$W/homeworld-mister/"
cp "$W/gardens-of-kadesh/COPYING.REULA" "$W/gardens-of-kadesh/COPYING.MIT" \
    "$W/gardens-of-kadesh/THIRD_PARTY_NOTICES.md" "$W/homeworld-mister/"
ls -la "$W/homeworld-mister"

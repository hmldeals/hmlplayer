#!/usr/bin/env bash
# OpenGL-only static libplacebo for the lean libmpv. MSYS2's own libplacebo
# drags in Vulkan + shaderc (11 MB+) even when linked statically.
# Source: git clone --recurse-submodules --branch v7.387.0
#         https://code.videolan.org/videolan/libplacebo.git  -> $DEPS/src/libplacebo-7.387.0
# Run inside MSYS2 UCRT64:  MSYSTEM=UCRT64 bash -l tools/lean/build-libplacebo.sh
set -euo pipefail

DEPS="${HML_DEPS:-/opt/hml-deps}"
VER="${PLACEBO_VER:-7.387.0}"
SRC="$DEPS/src/libplacebo-$VER"
BUILD="$DEPS/build/libplacebo"
PREFIX="$DEPS/prefix"
# meson's cmake dependency lookups need a home dir (Python reads USERPROFILE)
export HOME="$DEPS"
export USERPROFILE="${USERPROFILE:-$(cygpath -w "$DEPS")}"

rm -rf "${BUILD:?}"
meson setup "$BUILD" "$SRC" \
    --prefix="$PREFIX" \
    --buildtype=release \
    -Ddefault_library=static \
    -Dvulkan=disabled -Dvk-proc-addr=disabled -Dd3d11=disabled \
    -Dglslang=disabled -Dshaderc=disabled \
    -Dopengl=enabled -Dgl-proc-addr=enabled \
    -Dlcms=disabled -Ddovi=enabled -Dlibdovi=disabled -Dxxhash=disabled -Dunwind=disabled \
    -Ddemos=false -Dtests=false -Dbench=false -Dfuzz=false

meson compile -C "$BUILD"
meson install -C "$BUILD"
echo "libplacebo $VER (OpenGL only) installed to $PREFIX"

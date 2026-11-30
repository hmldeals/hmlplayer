#!/usr/bin/env bash
# Self-contained libmpv-2.dll for HML Player's lean build: links the
# decoder-only FFmpeg from build-ffmpeg.sh and MSYS2's static libass,
# libplacebo, dav1d, freetype... into one DLL. Only what HML uses is
# enabled (libmpv render API over OpenGL, WASAPI audio, D3D11/DXVA2 decode).
# Run inside MSYS2 UCRT64:  MSYSTEM=UCRT64 bash -l tools/lean/build-mpv.sh
set -euo pipefail

DEPS="${HML_DEPS:-/opt/hml-deps}"
VER="${MPV_VER:-0.42.0}"
SRC="$DEPS/src/mpv-$VER"
BUILD="$DEPS/build/mpv"
PREFIX="$DEPS/prefix"

# meson's cmake dependency lookups need a home dir (Python reads USERPROFILE)
export HOME="$DEPS"
export USERPROFILE="${USERPROFILE:-$(cygpath -w "$DEPS")}"

# Our FFmpeg and libplacebo first, so MSYS2's full builds are never picked up.
export PKG_CONFIG_PATH="$PREFIX/lib/pkgconfig"
export PKG_CONFIG_LIBDIR="$PREFIX/lib/pkgconfig:/ucrt64/lib/pkgconfig:/ucrt64/share/pkgconfig"

# mpv only compiles d3d11_helpers.c for its D3D11 renderer, but the D3D11
# hwdec filter (vf_d3d11vpp, part of d3d-hwaccel) needs it too. We build
# hwdec without the renderer, so include the file for d3d-hwaccel as well.
# (features['d3d-hwaccel'] is only defined further down, so test the option.)
sed -i -E "s/^(if features\['d3d11'\] or features\['egl-angle-win32'\] or \(features\['vulkan'\] and win32\))( or .*)?$/\1 or (win32 and get_option('d3d-hwaccel').allowed())/" "$SRC/meson.build"
grep -q "or (win32 and get_option('d3d-hwaccel').allowed())$" "$SRC/meson.build" || { echo "meson.build patch failed"; exit 1; }

rm -rf "${BUILD:?}"
meson setup "$BUILD" "$SRC" \
    --prefix="$PREFIX" \
    --buildtype=release \
    -Ddefault_library=shared \
    -Dprefer_static=true \
    -Db_lto=false \
    -Dc_link_args="-static-libgcc -static-libstdc++" \
    -Dlibmpv=true -Dcplayer=false \
    -Dauto_features=disabled \
    -Dgl=enabled -Dgl-win32=enabled -Dplain-gl=enabled \
    -Dvector=enabled -Dlibavdevice=disabled \
    -Dcuda-hwaccel=disabled -Dcuda-interop=disabled -Dvulkan=disabled -Dshaderc=disabled \
    -Dd3d-hwaccel=enabled -Dd3d9-hwaccel=enabled \
    -Dwasapi=enabled \
    -Diconv=enabled -Duchardet=enabled -Dzlib=enabled \
    -Dwin32-threads=enabled \
    -Dlua=disabled -Djavascript=disabled \
    -Dmanpage-build=disabled -Dhtml-build=disabled -Dpdf-build=disabled

meson compile -C "$BUILD"
meson install -C "$BUILD"
echo "libmpv $VER installed to $PREFIX"

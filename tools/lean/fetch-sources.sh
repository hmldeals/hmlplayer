#!/usr/bin/env bash
# Downloads the pinned upstream sources for the lean build into $HML_DEPS/src
# and verifies each one (SHA-256 for tarballs, exact commit for libplacebo).
# Run inside MSYS2 UCRT64 (local) or the GitHub Actions MSYS2 shell (CI).
set -euo pipefail

DEPS="${HML_DEPS:-/opt/hml-deps}"
SRC="$DEPS/src"
mkdir -p "$SRC"
cd "$SRC"

QT_BASE=https://download.qt.io/official_releases/qt/6.12/6.12.1/submodules

# name | url | sha256
TARBALLS=(
  "ffmpeg-9.1.tar.xz|https://ffmpeg.org/releases/ffmpeg-9.1.tar.xz|1a4d394ae63d190a526cd052eb4415c156b5c5e2df37efab41a7de0b8fde2433"
  "mpv-0.42.0.tar.gz|https://github.com/mpv-player/mpv/archive/refs/tags/v0.42.0.tar.gz|bcfebbfa2b65a6d88dc97ea18117831072373e38b5785a2afb874ed4df5070dd"
  "qtbase-everywhere-src-6.12.1.tar.xz|$QT_BASE/qtbase-everywhere-src-6.12.1.tar.xz|cd837bb9fd631e20439a04eaa0c2f252f19ad92fdf5adf10229d0fbc2fab2d53"
  "qtshadertools-everywhere-src-6.12.1.tar.xz|$QT_BASE/qtshadertools-everywhere-src-6.12.1.tar.xz|f8c5b9c91eca0927198918c537d1b4d515f96dc9a3b178a88a1ff1d2f85c7877"
  "qtdeclarative-everywhere-src-6.12.1.tar.xz|$QT_BASE/qtdeclarative-everywhere-src-6.12.1.tar.xz|91853e52d7ba958bfd85ea46b5efcf4a3b28b02e7bcd0e7c97a7b797ed6d1ecc"
)

for entry in "${TARBALLS[@]}"; do
    IFS='|' read -r name url sha <<<"$entry"
    if [ ! -f "$name" ] || ! echo "$sha  $name" | sha256sum -c --status; then
        echo "downloading $name"
        curl -fsSL --retry 3 -o "$name" "$url"
    fi
    echo "$sha  $name" | sha256sum -c -        # fails the build on any mismatch
    dir="${name%.tar.*}"
    [ -d "$dir" ] || tar -xf "$name"
done

# libplacebo: git tag v7.387.0 with submodules, pinned to its exact commit.
PLACEBO_DIR=libplacebo-7.387.0
PLACEBO_COMMIT=275f7dea27924cdd34ab2e6c20e448b6bc4fab65
if [ ! -d "$PLACEBO_DIR/.git" ]; then
    git -c advice.detachedHead=false clone -q --depth 1 --branch v7.387.0 \
        --recurse-submodules --shallow-submodules \
        https://code.videolan.org/videolan/libplacebo.git "$PLACEBO_DIR"
fi
actual="$(git -C "$PLACEBO_DIR" rev-parse HEAD)"
[ "$actual" = "$PLACEBO_COMMIT" ] || { echo "libplacebo commit mismatch: $actual"; exit 1; }

echo "all sources present and verified in $SRC"

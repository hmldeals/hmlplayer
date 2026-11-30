#!/usr/bin/env bash
# Builds HMLPlayer.exe against the lean stack (static Qt from build-qt.sh,
# libmpv from build-mpv.sh) and fills dist/HMLPlayer with just:
#   HMLPlayer.exe, libmpv-2.dll, hml-file.ico (+ any non-system DLL they import)
# Run inside MSYS2 UCRT64:  MSYSTEM=UCRT64 bash -l tools/lean/build-app.sh
set -euo pipefail

DEPS="${HML_DEPS:-/opt/hml-deps}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
BUILD="$ROOT/build-lean"
OUT="$ROOT/dist/HMLPlayer"

# cmake.exe is a native Windows program: give it C:/... paths, not /opt/...
WDEPS="$(cygpath -m "$DEPS")"
rm -rf "${BUILD:?}"
cmake -S "$ROOT" -B "$BUILD" -G Ninja -Wno-dev \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_PREFIX_PATH="$WDEPS/qt-static;$WDEPS/prefix" \
    -DMPV_INCLUDE_DIR="$WDEPS/prefix/include" \
    -DMPV_LIBRARY="$WDEPS/prefix/lib/libmpv.dll.a"
# Fail loudly if the shared MSYS2 Qt sneaked in instead of the static one.
grep -q "qt-static" "$BUILD/CMakeCache.txt" || { echo "static Qt not used"; exit 1; }
cmake --build "$BUILD"

rm -rf "${OUT:?}"
mkdir -p "$OUT"
cp "$BUILD/HMLPlayer.exe" "$DEPS/prefix/bin/libmpv-2.dll" "$ROOT/resources/hml-file.ico" "$OUT/"
strip --strip-unneeded "$OUT/HMLPlayer.exe" "$OUT/libmpv-2.dll"

# Pull in any non-Windows DLL still imported (should be none or very few).
for pass in 1 2 3 4; do
    added=0
    for name in $(objdump -p "$OUT"/*.exe "$OUT"/*.dll | sed -n 's/^[[:space:]]*DLL Name: //p' | tr -d '\r' | sort -fu); do
        [ -n "$(find "$OUT" -maxdepth 1 -iname "$name" -print -quit)" ] && continue
        src="$(find "$DEPS/prefix/bin" /ucrt64/bin -maxdepth 1 -iname "$name" -print -quit 2>/dev/null)"
        [ -z "$src" ] && continue
        cp "$src" "$OUT/"; added=$((added + 1)); echo "  + $name"
    done
    [ "$added" -eq 0 ] && break
done

echo "lean dist:"
ls -la "$OUT"
du -sh "$OUT"

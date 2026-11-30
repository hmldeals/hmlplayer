#!/usr/bin/env bash
# Collects build/HMLPlayer.exe plus every DLL, Qt plugin and QML module it
# needs into dist/HMLPlayer, so it runs on a PC without MSYS2.
# Run from Git Bash or an MSYS2 shell after building (build.ps1).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MINGW_BIN="${MINGW_BIN:-/c/msys64/ucrt64/bin}"
export PATH="$MINGW_BIN:$PATH"
OUT="$ROOT/dist/HMLPlayer"

rm -rf "${OUT:?}"
mkdir -p "$OUT"
cp "$ROOT/build/HMLPlayer.exe" "$OUT/"
cp "$ROOT/resources/hml-file.ico" "$OUT/"

# Qt libraries, platform/style/image plugins and the QML modules HML imports.
windeployqt6 --release --qmldir "$ROOT/qml" --no-translations \
    --no-system-d3d-compiler --no-opengl-sw \
    --skip-plugin-types qmltooling,generic,networkinformation \
    "$OUT/HMLPlayer.exe" 2>&1 | grep -v dxcompiler || true

# MSYS2's Qt looks for QML modules under share/qt6/qml relative to its DLLs;
# point it at the folders windeployqt just filled next to the exe.
cat > "$OUT/qt.conf" <<'EOF'
[Paths]
Prefix = .
Plugins = .
QmlImports = qml
EOF

# Everything else (libmpv, FFmpeg, codecs, GCC runtime...) from MSYS2.
# objdump reads each binary's import table without loading it (ntldd took
# ~6 s per file here); repeat until no new DLL turns up.
for pass in 1 2 3 4 5 6 7 8; do
    added=0
    while IFS= read -r name; do
        [ -z "$name" ] && continue
        [ -n "$(find "$OUT" -maxdepth 1 -iname "$name" -print -quit)" ] && continue
        src="$(find "$MINGW_BIN" -maxdepth 1 -iname "$name" -print -quit)"
        [ -z "$src" ] && continue          # a Windows system DLL
        cp "$src" "$OUT/"
        added=$((added + 1))
    done < <(
        find "$OUT" \( -iname '*.dll' -o -iname '*.exe' \) -print0 |
        xargs -0 objdump -p 2>/dev/null |
        sed -n 's/^[[:space:]]*DLL Name: \(.*\)$/\1/p' |
        tr -d '\r' | sort -fu
    )
    echo "pass $pass: +$added DLLs"
    [ "$added" -eq 0 ] && break
done

count=$(find "$OUT" -type f | wc -l)
size=$(du -sh "$OUT" | cut -f1)
echo "dist ready: $OUT ($count files, $size)"

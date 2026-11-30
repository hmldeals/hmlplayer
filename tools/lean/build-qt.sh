#!/usr/bin/env bash
# Minimal static Qt (qtbase + qtshadertools + qtdeclarative) for HML Player's
# lean build: no ICU, no widgets/sql/print/dbus/ssl/vulkan, only the Basic
# QtQuick.Controls style. Everything ends up linked into HMLPlayer.exe.
# Run inside MSYS2 UCRT64:  MSYSTEM=UCRT64 bash -l tools/lean/build-qt.sh
set -euo pipefail

DEPS="${HML_DEPS:-/opt/hml-deps}"
VER="${QT_VER:-6.12.1}"
QT="$DEPS/qt-static"
SRC="$DEPS/src"
BUILD="$DEPS/build"
JOBS="$(nproc)"

common=(
    -G Ninja
    -DCMAKE_BUILD_TYPE=Release
    -DQT_BUILD_TESTS=OFF -DQT_BUILD_EXAMPLES=OFF
    -DQT_UNITY_BUILD=ON
)

# ---- qtbase
cmake -S "$SRC/qtbase-everywhere-src-$VER" -B "$BUILD/qtbase" "${common[@]}" \
    -DCMAKE_INSTALL_PREFIX="$QT" \
    -DBUILD_SHARED_LIBS=OFF \
    -DFEATURE_static_runtime=ON \
    -DFEATURE_optimize_size=ON \
    -DINPUT_opengl=desktop -DFEATURE_vulkan=OFF \
    -DFEATURE_icu=OFF \
    -DFEATURE_widgets=OFF -DFEATURE_sql=OFF -DFEATURE_printsupport=OFF \
    -DFEATURE_testlib=OFF -DFEATURE_dbus=OFF -DFEATURE_concurrent=OFF \
    -DFEATURE_openssl=OFF -DFEATURE_brotli=OFF -DFEATURE_zstd=OFF -DFEATURE_glib=OFF \
    -DFEATURE_freetype=OFF -DFEATURE_fontconfig=OFF \
    -DFEATURE_jpeg=OFF -DFEATURE_gif=OFF \
    -DFEATURE_system_zlib=OFF -DFEATURE_system_pcre2=OFF -DFEATURE_system_harfbuzz=OFF \
    -DFEATURE_system_libpng=OFF -DFEATURE_system_doubleconversion=OFF \
    -DFEATURE_system_libb2=OFF -DFEATURE_system_md4c=OFF
cmake --build "$BUILD/qtbase" --parallel "$JOBS"
cmake --install "$BUILD/qtbase"

# ---- qtshadertools (needed to build QtQuick's shaders)
cmake -S "$SRC/qtshadertools-everywhere-src-$VER" -B "$BUILD/qtshadertools" "${common[@]}" \
    -DCMAKE_PREFIX_PATH="$QT" -DCMAKE_INSTALL_PREFIX="$QT"
cmake --build "$BUILD/qtshadertools" --parallel "$JOBS"
cmake --install "$BUILD/qtshadertools"

# ---- qtdeclarative (QML, QtQuick, Controls Basic, Dialogs, QtCore settings)
cmake -S "$SRC/qtdeclarative-everywhere-src-$VER" -B "$BUILD/qtdeclarative" "${common[@]}" \
    -DCMAKE_PREFIX_PATH="$QT" -DCMAKE_INSTALL_PREFIX="$QT" \
    -DFEATURE_qml_debug=OFF -DFEATURE_qml_preview=OFF \
    -DFEATURE_qml_xml_http_request=OFF \
    -DFEATURE_quick_particles=OFF \
    -DFEATURE_quickcontrols2_material=OFF -DFEATURE_quickcontrols2_universal=OFF \
    -DFEATURE_quickcontrols2_fusion=OFF -DFEATURE_quickcontrols2_imagine=OFF \
    -DFEATURE_quickcontrols2_windows=OFF -DFEATURE_quickcontrols2_fluentwinui3=OFF \
    -DFEATURE_quickcontrols2_macos=OFF -DFEATURE_quickcontrols2_ios=OFF
cmake --build "$BUILD/qtdeclarative" --parallel "$JOBS"
cmake --install "$BUILD/qtdeclarative"

echo "static Qt $VER installed to $QT"

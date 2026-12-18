#!/usr/bin/env bash
set -euo pipefail
set -x

REPO_ROOT="$(readlink -f "$(dirname "$(dirname "$0")")")"
OLD_CWD="$(readlink -f .)"
BUILD_DIR="$REPO_ROOT/build/appimage"
TOOLS_DIR="$BUILD_DIR/tools"
VERSION="$(cat "$REPO_ROOT/VERSION" 2>/dev/null || true)"
if [ -z "$VERSION" ]; then
    VERSION="unknown"
fi

if ! command -v qmake >/dev/null; then
    echo "qmake not found in PATH." >&2
    exit 1
fi
QTDIR="$(qmake -query QT_INSTALL_PREFIX)"

APPDIR="$BUILD_DIR/AppDir"

mkdir -p "$BUILD_DIR"
rm -rf "$APPDIR"
pushd "$BUILD_DIR"

# -r regenerates the Makefiles of the subprojects too, so that APP_VERSION is up to date.
qmake -r "$REPO_ROOT/cool-retro-term.pro"
# APP_VERSION is baked into main.o, and make does not rebuild it when only the define changes.
rm -f app/main.o
make -j"$(nproc)"

# Install targets from subprojects (the top-level install only installs the desktop file).
make -C app install INSTALL_ROOT="$APPDIR"
make install INSTALL_ROOT="$APPDIR"

popd

# The license of the terminal engine (MIT: its notice travels with the program).
GHOSTTY_VT_DIR="${GHOSTTY_VT_DIR:-/opt/ghostty-vt}"
mkdir -p "$APPDIR/usr/share/doc/carat"
cp "$GHOSTTY_VT_DIR/share/licenses/libghostty-vt.txt" "$APPDIR/usr/share/doc/carat/libghostty-vt-LICENSE.txt"

# Build AppImage using linuxdeploy and linuxdeploy-plugin-qt.
mkdir -p "$TOOLS_DIR"
LINUXDEPLOY="$TOOLS_DIR/linuxdeploy-x86_64.AppImage"
LINUXDEPLOY_QT="$TOOLS_DIR/linuxdeploy-plugin-qt-x86_64.AppImage"
if [ ! -x "$LINUXDEPLOY" ]; then
    wget -c -O "$LINUXDEPLOY" https://github.com/linuxdeploy/linuxdeploy/releases/download/continuous/linuxdeploy-x86_64.AppImage
    chmod +x "$LINUXDEPLOY"
fi
if [ ! -x "$LINUXDEPLOY_QT" ]; then
    wget -c -O "$LINUXDEPLOY_QT" https://github.com/linuxdeploy/linuxdeploy-plugin-qt/releases/download/continuous/linuxdeploy-plugin-qt-x86_64.AppImage
    chmod +x "$LINUXDEPLOY_QT"
fi

export QML_SOURCES_PATHS="$REPO_ROOT/app"

# linuxdeploy wants the icon file named after the Icon= key of the desktop file.
cp "$REPO_ROOT/app/icons/256x256/carat.png" "$BUILD_DIR/carat.png"

pushd "$BUILD_DIR"

export EXTRA_PLATFORM_PLUGINS="libqwayland.so;"
export EXTRA_QT_MODULES="waylandcompositor;waylandclient"
export DEPLOY_PLATFORM_THEMES=true
export LINUXDEPLOY_EXCLUDED_LIBRARIES="libmysqlclient.so;libqsqlmimer.so;libqsqlmysql.so;libqsqlodbc.so;libqsqlpsql.so;libqsqloci.so;libqsqlibase.so"

"$LINUXDEPLOY" \
    --appdir "$APPDIR" \
    -e "$APPDIR/usr/bin/carat" \
    -i "$BUILD_DIR/carat.png" \
    -d "$REPO_ROOT/carat.desktop" \
    --plugin qt \
    --output appimage

APPIMAGE_PATH="$(ls -1 ./*.AppImage | head -n 1)"
APPIMAGE_OUT="carat-${VERSION}.AppImage"
mv "$APPIMAGE_PATH" "$OLD_CWD/$APPIMAGE_OUT"
popd

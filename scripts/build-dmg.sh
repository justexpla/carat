#!/usr/bin/env bash
# Build carat.app and its DMG on macOS (Apple Silicon). Needs Qt 6 (qmake in PATH, to find it;
# with the qtshadertools and qt5compat modules), CMake and the Xcode command line tools.
#
# The terminal engine, libghostty-vt, is built here with Zig, of the versions docker/Dockerfile
# uses for Linux; GHOSTTY_VT_DIR=/prefix uses one built elsewhere instead.
set -euo pipefail
set -x

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
OLD_CWD="$(pwd -P)"
BUILD_DIR="$REPO_ROOT/build/dmg"
APP="carat.app"
QML_DIR="$REPO_ROOT/app/qml"
JOBS="${JOBS:-$(sysctl -n hw.ncpu 2>/dev/null || echo 4)}"
VERSION="$(cat "$REPO_ROOT/VERSION" 2>/dev/null || true)"
if [ -z "$VERSION" ]; then
    VERSION="unknown"
fi

if [ "$(uname -m)" != "arm64" ]; then
    echo "Only Apple Silicon (arm64) is supported for now." >&2
    exit 1
fi
if ! command -v qmake >/dev/null; then
    echo "qmake not found in PATH." >&2
    exit 1
fi
QT_DIR="${QT_DIR:-$(qmake -query QT_INSTALL_PREFIX)}"
QT_BIN="${QT_DIR%/}/bin"

mkdir -p "$BUILD_DIR"

# The terminal engine.
dockerfile_arg() {
    sed -n "s/^ARG $1=//p" "$REPO_ROOT/docker/Dockerfile"
}
ZIG_VERSION="$(dockerfile_arg ZIG_VERSION)"
# Zig for macOS on arm64: https://ziglang.org/download/index.json, "aarch64-macos".
ZIG_MACOS_SHA256="75f1bc7a1e9852f17ec9a0c1895f767c4ec56d46bc8a834920eece1d0359dd8d"
GHOSTTY_VT_VERSION="$(dockerfile_arg GHOSTTY_VT_VERSION)"
GHOSTTY_VT_SHA256="$(dockerfile_arg GHOSTTY_VT_SHA256)"
GHOSTTY_VT_DEPS_SHA256="$(dockerfile_arg GHOSTTY_VT_DEPS_SHA256)"

if [ -z "${GHOSTTY_VT_DIR:-}" ]; then
    GHOSTTY_VT_DIR="$BUILD_DIR/ghostty-vt-$GHOSTTY_VT_VERSION"
    if [ ! -f "$GHOSTTY_VT_DIR/lib/libghostty-vt.a" ]; then
        VT_WORK="$BUILD_DIR/ghostty-vt-work"
        rm -rf "${VT_WORK:?}"
        mkdir -p "$VT_WORK"
        pushd "$VT_WORK"
        zig_tar="zig-aarch64-macos-${ZIG_VERSION}.tar.xz"
        vt_base="https://release.files.ghostty.org/libghostty-vt/${GHOSTTY_VT_VERSION}"
        vt_tar="libghostty-vt-${GHOSTTY_VT_VERSION}.tar.gz"
        vt_deps="libghostty-vt-${GHOSTTY_VT_VERSION}-deps.tar.gz"
        curl -fsSLO "https://ziglang.org/download/${ZIG_VERSION}/$zig_tar"
        curl -fsSLO "$vt_base/$vt_tar"
        curl -fsSLO "$vt_base/$vt_deps"
        echo "$ZIG_MACOS_SHA256  $zig_tar" | shasum -a 256 -c -
        echo "$GHOSTTY_VT_SHA256  $vt_tar" | shasum -a 256 -c -
        echo "$GHOSTTY_VT_DEPS_SHA256  $vt_deps" | shasum -a 256 -c -
        tar -xJf "$zig_tar"
        tar -xzf "$vt_tar"
        tar -xzf "$vt_deps"
        cd "libghostty-vt-${GHOSTTY_VT_VERSION}"
        # Its build asks git for the version: it must not find carat's repository, with carat's tags.
        GIT_CEILING_DIRECTORIES="$VT_WORK" \
        ZIG_GLOBAL_CACHE_DIR="$VT_WORK/cache" "$VT_WORK/zig-aarch64-macos-${ZIG_VERSION}/zig" build \
            --prefix "$GHOSTTY_VT_DIR" \
            --system "../libghostty-vt-${GHOSTTY_VT_VERSION}-deps" \
            -Doptimize=ReleaseFast -Dcpu=baseline
        mkdir -p "$GHOSTTY_VT_DIR/share/licenses"
        cp LICENSE "$GHOSTTY_VT_DIR/share/licenses/libghostty-vt.txt"
        popd
        rm -rf "${VT_WORK:?}"
    fi
fi

DMG_OUT="carat-${VERSION}-arm64.dmg"
rm -f "$BUILD_DIR/$DMG_OUT"
rm -rf "${BUILD_DIR:?}/$APP"

cmake -S "$REPO_ROOT" -B "$BUILD_DIR/cmake" -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_PREFIX_PATH="$QT_DIR" -DGHOSTTY_VT_DIR="$GHOSTTY_VT_DIR"
cmake --build "$BUILD_DIR/cmake" -j "$JOBS"
# carat.app into the build folder.
cmake --install "$BUILD_DIR/cmake" --prefix "$BUILD_DIR"

pushd "$BUILD_DIR"

"$QT_BIN/macdeployqt" "$APP" -qmldir="$QML_DIR"

rm -f "$APP/Contents/PlugIns/sqldrivers/"libqsql{odbc,psql,mimer}.dylib 2>/dev/null || true

# Remove stale signatures and ad-hoc sign so Gatekeeper doesn't report corruption.
codesign --remove-signature "$APP" 2>/dev/null || true
rm -rf "$APP/Contents/_CodeSignature"
codesign --force --deep --sign - "$APP"

# What the DMG shows: the app, and Applications to drag it to.
DMG_ROOT="$BUILD_DIR/dmg-root"
rm -rf "${DMG_ROOT:?}"
mkdir "$DMG_ROOT"
ditto "$APP" "$DMG_ROOT/$APP"
ln -s /Applications "$DMG_ROOT/Applications"
hdiutil create -volname carat -srcfolder "$DMG_ROOT" -ov -format UDZO "$DMG_OUT"
rm -rf "${DMG_ROOT:?}"
mv "$BUILD_DIR/$DMG_OUT" "$OLD_CWD/$DMG_OUT"
popd

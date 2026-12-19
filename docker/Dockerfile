# Build environment for the Linux AppImage.
# Mirrors .github/workflows/release.yml: Ubuntu 22.04 + Qt from the official binaries.
FROM ubuntu:22.04

ARG QT_VERSION=6.10.0
ARG AQT_VERSION=3.3.0
# A fixed mirror: download.qt.io redirects to a nearby one, and some refuse the installer
# (ftp.icm.edu.pl answers it with 403, which aqt reports as a corrupted archive).
ARG QT_BASE=https://ftp.fau.de/qtproject/

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
        # toolchain
        build-essential ca-certificates file git python3-pip rsync wget \
        # headers needed to compile against Qt
        libgl1-mesa-dev libegl1-mesa-dev libvulkan-dev libxkbcommon-dev \
        # libraries used by Qt and its plugins, bundled into the AppImage by linuxdeploy
        libcups2 libdbus-1-3 libfontconfig1 libfreetype6 libglib2.0-0 libgtk-3-0 \
        libwayland-client0 libwayland-cursor0 libwayland-egl1 libwayland-server0 \
        libx11-xcb1 libxkbcommon-x11-0 \
        libxcb-cursor0 libxcb-glx0 libxcb-icccm4 libxcb-image0 libxcb-keysyms1 \
        libxcb-randr0 libxcb-render-util0 libxcb-render0 libxcb-shape0 libxcb-shm0 \
        libxcb-sync1 libxcb-util1 libxcb-xfixes0 libxcb-xinerama0 libxcb-xkb1 \
    && rm -rf /var/lib/apt/lists/*

RUN pip3 install --no-cache-dir "aqtinstall==${AQT_VERSION}" \
    && cd /tmp \
    && aqt install-qt --base "${QT_BASE}" linux desktop "${QT_VERSION}" linux_gcc_64 \
        -m qt5compat qtshadertools -O /opt/Qt \
    && ln -s "/opt/Qt/${QT_VERSION}/gcc_64" /opt/qt \
    && rm -f /tmp/aqtinstall.log

# X11 headers for the global hotkey. A separate layer, so that adding it did not invalidate the Qt layer.
RUN apt-get update && apt-get install -y --no-install-recommends libxcb1-dev \
    && rm -rf /var/lib/apt/lists/*

# The terminal engine: libghostty-vt, built with Zig from its release tarballs (source + Zig
# packages, so that the build itself needs no network). Installed to /opt/ghostty-vt.
# A Zig release fits one libghostty-vt release: see minimum_zig_version in its build.zig.zon.
ARG ZIG_VERSION=0.17.1
ARG ZIG_SHA256=3581863e3cbcfd0fce0efc682ce7e9e93da96668a977791d356a26d2a7e9b17a
ARG GHOSTTY_VT_VERSION=1.1.0
ARG GHOSTTY_VT_SHA256=e6bc7f1299b57c74c61fbf8d8a05cc102974d0a848731dae568bb7a362eee570
ARG GHOSTTY_VT_DEPS_SHA256=a4165a3ad16193a0740eb77d1b1379d43cfd90f42d42a89bf74ce21794eb5ac8
RUN apt-get update && apt-get install -y --no-install-recommends xz-utils pkg-config \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir /tmp/vt && cd /tmp/vt \
    && wget -q "https://ziglang.org/download/${ZIG_VERSION}/zig-x86_64-linux-${ZIG_VERSION}.tar.xz" \
    && echo "${ZIG_SHA256}  zig-x86_64-linux-${ZIG_VERSION}.tar.xz" | sha256sum -c - \
    && tar -xJf "zig-x86_64-linux-${ZIG_VERSION}.tar.xz" \
    && base="https://release.files.ghostty.org/libghostty-vt/${GHOSTTY_VT_VERSION}" \
    && wget -q "$base/libghostty-vt-${GHOSTTY_VT_VERSION}.tar.gz" "$base/libghostty-vt-${GHOSTTY_VT_VERSION}-deps.tar.gz" \
    && echo "${GHOSTTY_VT_SHA256}  libghostty-vt-${GHOSTTY_VT_VERSION}.tar.gz" | sha256sum -c - \
    && echo "${GHOSTTY_VT_DEPS_SHA256}  libghostty-vt-${GHOSTTY_VT_VERSION}-deps.tar.gz" | sha256sum -c - \
    && tar -xzf "libghostty-vt-${GHOSTTY_VT_VERSION}.tar.gz" \
    && tar -xzf "libghostty-vt-${GHOSTTY_VT_VERSION}-deps.tar.gz" \
    && cd "libghostty-vt-${GHOSTTY_VT_VERSION}" \
    && ZIG_GLOBAL_CACHE_DIR=/tmp/vt/cache "/tmp/vt/zig-x86_64-linux-${ZIG_VERSION}/zig" build \
        --prefix /opt/ghostty-vt \
        --system "../libghostty-vt-${GHOSTTY_VT_VERSION}-deps" \
        -Doptimize=ReleaseFast -Dcpu=baseline \
    && mkdir -p /opt/ghostty-vt/share/licenses \
    && cp LICENSE /opt/ghostty-vt/share/licenses/libghostty-vt.txt \
    && cd / && rm -rf /tmp/vt

ENV PATH=/opt/qt/bin:$PATH \
    LD_LIBRARY_PATH=/opt/qt/lib \
    # There is no FUSE in the container: linuxdeploy has to unpack itself.
    APPIMAGE_EXTRACT_AND_RUN=1

# CMake and Ninja for carat's own build (Ubuntu 22.04 has an older CMake). Last, so that adding
# them did not invalidate the layers of Qt and libghostty-vt.
RUN pip3 install --no-cache-dir "cmake==3.31.*" ninja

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

ENV PATH=/opt/qt/bin:$PATH \
    LD_LIBRARY_PATH=/opt/qt/lib \
    # There is no FUSE in the container: linuxdeploy has to unpack itself.
    APPIMAGE_EXTRACT_AND_RUN=1

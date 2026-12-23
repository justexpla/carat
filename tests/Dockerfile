# Where the end-to-end tests run: a plain Ubuntu desktop without Qt, so that a library missing in the
# AppImage shows. Used by scripts/test.sh.
FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
        # a desktop: X server, window manager, session bus, software OpenGL, fonts
        xvfb openbox dbus dbus-x11 libgl1 libopengl0 libegl1 libgl1-mesa-dri fonts-dejavu-core \
        # carat's buttons and texts for the tests, through accessibility
        at-spi2-core gir1.2-atspi-2.0 python3-gi \
        # keys, mouse, screenshots, clipboard
        xdotool x11-utils imagemagick xclip \
        # the tests
        python3-pytest python3-pytest-xdist python3-pytest-timeout \
        # what the AppImage expects of any desktop
        libfontconfig1 libfreetype6 libharfbuzz0b libfribidi0 libgpg-error0 libx11-6 libx11-xcb1 libxcb1 \
        ca-certificates libssl3t64 openssl procps \
    && rm -rf /var/lib/apt/lists/*

# The update test has a GitHub of its own (see test_update.py), which only this image trusts.
RUN openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj /CN=api.github.com \
        -addext subjectAltName=DNS:api.github.com -keyout /etc/ssl/fake-github.key \
        -out /usr/local/share/ca-certificates/fake-github.crt \
    && chmod a+r /etc/ssl/fake-github.key && update-ca-certificates

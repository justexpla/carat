#!/usr/bin/env bash
# Build the Linux AppImage inside Docker, so that Qt and the toolchain stay off the host.
#
#   scripts/docker-build.sh           build the AppImage into the repository root
#   scripts/docker-build.sh CMD...    run a command in the build container instead (e.g. bash)
set -euo pipefail

REPO_ROOT="$(readlink -f "$(dirname "$0")/..")"
IMAGE="carat-build"

if [ ! -e "$REPO_ROOT/KDSingleApplication/src" ]; then
    echo "Submodules are missing, run: git submodule update --init --recursive" >&2
    exit 1
fi

# Docker caches the layers: this is slow only on the first run.
PREVIOUS="$(docker images -q "$IMAGE")"
docker build -t "$IMAGE" "$REPO_ROOT/docker"
# After a change of the Dockerfile the image it replaced would stay, without a name.
if [ -n "$PREVIOUS" ] && [ "$PREVIOUS" != "$(docker images -q "$IMAGE")" ]; then
    docker rmi "$PREVIOUS" > /dev/null || true
fi

if [ $# -eq 0 ]; then
    set -- ./scripts/build-appimage.sh
fi

TTY_ARGS=()
if [ -t 0 ] && [ -t 1 ]; then
    TTY_ARGS=(-it)
fi

# Run as the current user, so that build results are not owned by root.
exec docker run --rm "${TTY_ARGS[@]}" \
    --user "$(id -u):$(id -g)" \
    -e HOME=/tmp \
    -v "$REPO_ROOT:$REPO_ROOT" \
    -w "$REPO_ROOT" \
    "$IMAGE" "$@"

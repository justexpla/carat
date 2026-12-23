#!/usr/bin/env bash
# End-to-end tests: the built AppImage on a virtual desktop in Docker (see tests/e2e).
#
#   scripts/test.sh                  all of them, on carat.AppImage in the repository root
#   scripts/test.sh -k tabs          arguments go to pytest
#   JOBS=1 scripts/test.sh           one at a time (3 by default)
#
# Failed tests leave their screenshots and logs in build/test-results.
set -euo pipefail

REPO_ROOT="$(readlink -f "$(dirname "$0")/..")"
IMAGE="carat-test"
RESULTS="$REPO_ROOT/build/test-results"

if [ ! -x "$REPO_ROOT/carat.AppImage" ]; then
    echo "carat.AppImage is missing, build it first: scripts/docker-build.sh" >&2
    exit 1
fi

docker build -q -t "$IMAGE" "$REPO_ROOT/tests" > /dev/null
mkdir -p "$RESULTS"
rm -f "${RESULTS:?}"/*.png "${RESULTS:?}"/*.log

# The limits keep the computer usable meanwhile. The AppImage is unpacked once for all tests: there
# is no FUSE in a container.
exec docker run --rm --init --user "$(id -u):$(id -g)" --cpus 4 --memory 3g --shm-size 256m \
    -v "$REPO_ROOT:/repo:ro" -v "$RESULTS:/results" -w /tmp \
    -e RESULTS=/results -e CARAT=/tmp/squashfs-root/AppRun -e PYTHONDONTWRITEBYTECODE=1 \
    "$IMAGE" sh -c '/repo/carat.AppImage --appimage-extract > /dev/null
        exec python3 -m pytest /repo/tests/e2e -p no:cacheprovider --timeout 90 -q -n "$0" "$@"' \
    "${JOBS:-3}" "$@"

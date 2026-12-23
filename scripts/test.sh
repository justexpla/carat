#!/usr/bin/env bash
# The tests of carat, in Docker.
#
#   scripts/test.sh                  all of them
#   scripts/test.sh unit             the fast ones: parts of carat, built from the sources (tests/unit)
#   scripts/test.sh e2e [ARGS]       carat.AppImage in the repository root, as it is, on a virtual
#                                    desktop (tests/e2e); arguments go to pytest, e.g. -k tabs
#   JOBS=1 scripts/test.sh e2e       one at a time (3 by default)
#
# Failed e2e tests leave their screenshots and logs in build/test-results.
set -euo pipefail

REPO_ROOT="$(readlink -f "$(dirname "$0")/..")"
cd "$REPO_ROOT"

unit() {
    BUILDKIT_PROGRESS=quiet scripts/docker-build.sh sh -ec '
        log=build/tests/build.log
        mkdir -p build/tests
        { cmake -S . -B build/tests -G Ninja -DCMAKE_BUILD_TYPE=Release -DCARAT_TESTS=ON \
                -DCMAKE_PREFIX_PATH="$(qmake -query QT_INSTALL_PREFIX)" &&
            cmake --build build/tests --target carat_tests -j 4; } > "$log" 2>&1 || { tail -n 60 "$log"; exit 1; }
        ctest --test-dir build/tests --output-on-failure -j 4'
}

e2e() {
    local results="$REPO_ROOT/build/test-results"
    if [ ! -x carat.AppImage ]; then
        echo "carat.AppImage is missing, build it first: scripts/docker-build.sh" >&2
        return 1
    fi
    local previous
    previous="$(docker images -q carat-test)"
    docker build -q -t carat-test tests > /dev/null
    # As in docker-build.sh: the image it replaced would stay.
    if [ -n "$previous" ] && [ "$previous" != "$(docker images -q carat-test)" ]; then
        docker rmi "$previous" > /dev/null || true
    fi
    mkdir -p "$results"
    rm -f "${results:?}"/*.png "${results:?}"/*.log

    # The limits keep the computer usable meanwhile. The AppImage is unpacked once for all tests:
    # there is no FUSE in a container.
    docker run --rm --init --user "$(id -u):$(id -g)" --cpus 4 --memory 3g --shm-size 256m \
        --add-host api.github.com:127.0.0.1 \
        -v "$REPO_ROOT:/repo:ro" -v "$results:/results" -w /tmp \
        -e RESULTS=/results -e CARAT=/tmp/squashfs-root/AppRun -e PYTHONDONTWRITEBYTECODE=1 \
        carat-test sh -c '/repo/carat.AppImage --appimage-extract > /dev/null
            exec python3 -m pytest /repo/tests/e2e -p no:cacheprovider --timeout 90 -q -n "$0" "$@"' \
        "${JOBS:-3}" "$@"
}

case "${1:-all}" in
    all) unit && e2e ;;
    unit) unit ;;
    e2e) shift; e2e "$@" ;;
    *) echo "Usage: scripts/test.sh [unit | e2e [pytest arguments]]" >&2; exit 2 ;;
esac

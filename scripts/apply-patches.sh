#!/usr/bin/env bash
# Applies carat's own changes to the qmltermwidget submodule (patches/qmltermwidget/*.patch).
# The submodule stays the upstream one; the patches are applied on top of it before a build.
# Already applied patches are skipped, so the script can run before every build.
set -euo pipefail

REPO_ROOT="$(readlink -f "$(dirname "$(dirname "$0")")")"
SUBMODULE="$REPO_ROOT/qmltermwidget"

for patch in "$REPO_ROOT"/patches/qmltermwidget/*.patch; do
    [ -e "$patch" ] || continue
    name="$(basename "$patch")"
    if git -C "$SUBMODULE" apply --reverse --check "$patch" 2>/dev/null; then
        echo "Patch already applied: $name"
    else
        git -C "$SUBMODULE" apply "$patch"
        echo "Patch applied: $name"
    fi
done

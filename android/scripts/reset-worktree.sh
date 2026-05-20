#!/bin/bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

usage() {
    cat <<'EOF'
Usage:
  android/scripts/reset-worktree.sh [options]

Options:
  --keep-out    Keep out/ build artifacts
  --keep-dist   Keep dist/ packaged outputs
  --hard        Also discard unexpected local changes inside third_party/qemu and third_party/glib

This script restores the superproject to a re-runnable state by:
  - reversing known QEMU patch files if they are currently applied
  - removing generated subproject symlinks
  - deleting dist/ and out/ by default

Use --hard only if you explicitly want to discard local edits inside upstream submodules.
EOF
}

keep_out="0"
keep_dist="0"
hard_reset="0"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --keep-out)
            keep_out="1"
            shift
            ;;
        --keep-dist)
            keep_dist="1"
            shift
            ;;
        --hard)
            hard_reset="1"
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown argument: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

bash "${SCRIPT_DIR}/ensure-submodules.sh"

patch_dir="${ANDROID_DIR}/patches"
qemu_dir="${THIRD_PARTY_DIR}/qemu"
glib_dir="${THIRD_PARTY_DIR}/glib"

shopt -s nullglob
patches=("${patch_dir}"/*.patch)
shopt -u nullglob

for patch in "${patches[@]}"; do
    if git -C "${qemu_dir}" apply --reverse --check "${patch}" >/dev/null 2>&1; then
        git -C "${qemu_dir}" apply --reverse "${patch}"
        echo "Reversed patch: $(basename "${patch}")"
    else
        echo "Patch not applied, skipping: $(basename "${patch}")"
    fi
done

rm -f "${qemu_dir}/subprojects/dtc"
rm -f "${qemu_dir}/subprojects/keycodemapdb"
rm -rf "${qemu_dir}/subprojects/berkeley-softfloat-3"
rm -rf "${qemu_dir}/subprojects/berkeley-testfloat-3"
rm -f "${glib_dir}/subprojects/proxy-libintl-0.5"

if [[ "${hard_reset}" == "1" ]]; then
    git -C "${qemu_dir}" reset --hard HEAD
    git -C "${qemu_dir}" clean -fd
    git -C "${glib_dir}" reset --hard HEAD
    git -C "${glib_dir}" clean -fd
    echo "Discarded local changes in third_party/qemu and third_party/glib"
fi

if [[ "${keep_out}" != "1" ]]; then
    rm -rf "${OUT_DIR}"
    echo "Removed ${OUT_DIR}"
fi

if [[ "${keep_dist}" != "1" ]]; then
    rm -rf "${DIST_ROOT}"
    echo "Removed ${DIST_ROOT}"
fi

echo "Reset complete."

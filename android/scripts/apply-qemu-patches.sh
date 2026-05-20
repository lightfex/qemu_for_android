#!/bin/bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

bash "${SCRIPT_DIR}/ensure-submodules.sh"

patch_dir="${ANDROID_DIR}/patches"
target_dir="${THIRD_PARTY_DIR}/qemu"

shopt -s nullglob
patches=("${patch_dir}"/*.patch)
shopt -u nullglob

[[ "${#patches[@]}" -gt 0 ]] || die "No patch files found in ${patch_dir}"

for patch in "${patches[@]}"; do
    if git -C "${target_dir}" apply --reverse --check "${patch}" >/dev/null 2>&1; then
        echo "Patch already applied: $(basename "${patch}")"
        continue
    fi

    git -C "${target_dir}" apply --check "${patch}"
    git -C "${target_dir}" apply "${patch}"
    echo "Applied patch: $(basename "${patch}")"
done

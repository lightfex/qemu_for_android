#!/bin/bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

bash "${SCRIPT_DIR}/ensure-submodules.sh"

subprojects_dir="${THIRD_PARTY_DIR}/qemu/subprojects"
mkdir -p "${subprojects_dir}"

prepare_wrap_subproject() {
    local name="$1"
    local upstream_dir="${THIRD_PARTY_DIR}/${name}"
    local package_dir="${subprojects_dir}/packagefiles/${name}"
    local target_dir="${subprojects_dir}/${name}"

    [[ -d "${upstream_dir}" ]] || die "Missing upstream submodule directory: ${upstream_dir}"
    [[ -f "${package_dir}/meson.build" ]] || die "Missing packagefile meson.build: ${package_dir}/meson.build"
    [[ -f "${package_dir}/meson_options.txt" ]] || die "Missing packagefile meson_options.txt: ${package_dir}/meson_options.txt"

    rm -rf "${target_dir}"
    mkdir -p "${target_dir}"

    ln -sfn "../../../${name}/COPYING.txt" "${target_dir}/COPYING.txt"
    ln -sfn "../../../${name}/README.html" "${target_dir}/README.html"
    ln -sfn "../../../${name}/README.md" "${target_dir}/README.md"
    ln -sfn "../../../${name}/README.txt" "${target_dir}/README.txt"
    ln -sfn "../../../${name}/build" "${target_dir}/build"
    ln -sfn "../../../${name}/doc" "${target_dir}/doc"
    ln -sfn "../../../${name}/source" "${target_dir}/source"
    ln -sfn "../packagefiles/${name}/meson.build" "${target_dir}/meson.build"
    ln -sfn "../packagefiles/${name}/meson_options.txt" "${target_dir}/meson_options.txt"
}

ln -sfn ../../dtc "${subprojects_dir}/dtc"
ln -sfn ../../keycodemapdb "${subprojects_dir}/keycodemapdb"
prepare_wrap_subproject berkeley-softfloat-3
prepare_wrap_subproject berkeley-testfloat-3

[[ -e "${subprojects_dir}/keycodemapdb/README" ]] || \
    die "Missing keycodemapdb README after wiring qemu subprojects"
[[ -f "${subprojects_dir}/berkeley-softfloat-3/meson.build" ]] || \
    die "Missing berkeley-softfloat-3 meson.build after wiring qemu subprojects"
[[ -f "${subprojects_dir}/berkeley-testfloat-3/meson.build" ]] || \
    die "Missing berkeley-testfloat-3 meson.build after wiring qemu subprojects"

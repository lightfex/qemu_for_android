#!/bin/bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

bash "${SCRIPT_DIR}/ensure-submodules.sh"
setup_android_env
ensure_command autoreconf

prefix="${PREFIX:-$(prefix_dir_for_abi "${ANDROID_ABI}")}"
build_dir="${1:-$(build_dir_for_component libffi "${ANDROID_ABI}")}"
source_dir="${THIRD_PARTY_DIR}/libffi"

mkdir -p "${build_dir}" "${prefix}"

if [[ ! -x "${source_dir}/configure" ]]; then
    (
        cd "${source_dir}"
        ./autogen.sh
    )
fi

(
    cd "${build_dir}"
    export MAKEINFO=true
    "${source_dir}/configure" \
        --build="$(host_build_triplet)" \
        --host="${ANDROID_TRIPLE}" \
        --prefix="${prefix}" \
        --libdir="${prefix}/lib" \
        --disable-static \
        --enable-shared
    run_make MAKEINFO=true
    make install MAKEINFO=true
)

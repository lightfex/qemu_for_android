#!/bin/bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

bash "${SCRIPT_DIR}/ensure-submodules.sh"
setup_android_env
ensure_command cmake
ensure_command ninja

prefix="${PREFIX:-$(prefix_dir_for_abi "${ANDROID_ABI}")}"
build_dir="${1:-$(build_dir_for_component zlib "${ANDROID_ABI}")}"

mkdir -p "${build_dir}" "${prefix}"

cmake -S "${THIRD_PARTY_DIR}/zlib" -B "${build_dir}" -G Ninja \
    -DCMAKE_TOOLCHAIN_FILE="${NDK}/build/cmake/android.toolchain.cmake" \
    -DANDROID_ABI="${ANDROID_ABI}" \
    -DANDROID_PLATFORM="android-${ANDROID_API}" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="${prefix}" \
    -DBUILD_SHARED_LIBS=ON \
    -DZLIB_BUILD_EXAMPLES=OFF \
    -DINSTALL_PKGCONFIG_DIR=lib/pkgconfig

cmake --build "${build_dir}"
cmake --install "${build_dir}"

if [[ -f "${PROJECT_ROOT}/lib/pkgconfig/zlib.pc" && \
      ! -f "${prefix}/lib/pkgconfig/zlib.pc" ]]; then
    mkdir -p "${prefix}/lib/pkgconfig"
    install -m 0644 "${PROJECT_ROOT}/lib/pkgconfig/zlib.pc" \
        "${prefix}/lib/pkgconfig/zlib.pc"
fi

if [[ -f "${PROJECT_ROOT}/lib/pkgconfig/zlib.pc" ]]; then
    rm -f "${PROJECT_ROOT}/lib/pkgconfig/zlib.pc"
    rmdir --ignore-fail-on-non-empty "${PROJECT_ROOT}/lib/pkgconfig" 2>/dev/null || true
    rmdir --ignore-fail-on-non-empty "${PROJECT_ROOT}/lib" 2>/dev/null || true
fi

if [[ -f "${THIRD_PARTY_DIR}/zlib/zconf.h.included" && \
      ! -f "${THIRD_PARTY_DIR}/zlib/zconf.h" ]]; then
    mv "${THIRD_PARTY_DIR}/zlib/zconf.h.included" "${THIRD_PARTY_DIR}/zlib/zconf.h"
fi

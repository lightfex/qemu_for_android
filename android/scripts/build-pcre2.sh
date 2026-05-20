#!/bin/bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

bash "${SCRIPT_DIR}/ensure-submodules.sh"
setup_android_env
ensure_command cmake
ensure_command ninja

prefix="${PREFIX:-$(prefix_dir_for_abi "${ANDROID_ABI}")}"
build_dir="${1:-$(build_dir_for_component pcre2 "${ANDROID_ABI}")}"

mkdir -p "${build_dir}" "${prefix}"

cmake -S "${THIRD_PARTY_DIR}/pcre2" -B "${build_dir}" -G Ninja \
    -DCMAKE_TOOLCHAIN_FILE="${NDK}/build/cmake/android.toolchain.cmake" \
    -DANDROID_ABI="${ANDROID_ABI}" \
    -DANDROID_PLATFORM="android-${ANDROID_API}" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="${prefix}" \
    -DCMAKE_INSTALL_LIBDIR=lib \
    -DBUILD_SHARED_LIBS=ON \
    -DBUILD_STATIC_LIBS=OFF \
    -DPCRE2_BUILD_PCRE2_8=ON \
    -DPCRE2_BUILD_PCRE2_16=OFF \
    -DPCRE2_BUILD_PCRE2_32=OFF \
    -DPCRE2_BUILD_PCRE2GREP=OFF \
    -DPCRE2_BUILD_TESTS=OFF \
    -DPCRE2_SUPPORT_JIT=OFF

cmake --build "${build_dir}"
cmake --install "${build_dir}"

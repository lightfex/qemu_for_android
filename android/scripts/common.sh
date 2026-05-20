#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ANDROID_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
PROJECT_ROOT="$(cd "${ANDROID_DIR}/.." && pwd)"
THIRD_PARTY_DIR="${PROJECT_ROOT}/third_party"
OUT_DIR="${OUT_DIR:-${PROJECT_ROOT}/out}"
DIST_ROOT="${DIST_ROOT:-${PROJECT_ROOT}/dist}"

DEFAULT_NDK=""
DEFAULT_ANDROID_API="28"
DEFAULT_QEMU_TARGET="aarch64-linux-user"
DEFAULT_ADB_SERIAL=""

die() {
    echo "$*" >&2
    exit 1
}

ensure_command() {
    command -v "$1" >/dev/null 2>&1 || die "Missing required command: $1"
}

normalize_android_abi() {
    case "${1}" in
        x86_64)
            printf '%s\n' "x86_64"
            ;;
        arm64-v8a|aarch64)
            printf '%s\n' "arm64-v8a"
            ;;
        *)
            die "Unsupported ANDROID_ABI: ${1}"
            ;;
    esac
}

android_triple_for_abi() {
    case "${1}" in
        x86_64)
            printf '%s\n' "x86_64-linux-android"
            ;;
        arm64-v8a)
            printf '%s\n' "aarch64-linux-android"
            ;;
        *)
            die "Unsupported ANDROID_ABI: ${1}"
            ;;
    esac
}

host_cpu_family_for_abi() {
    case "${1}" in
        x86_64)
            printf '%s\n' "x86_64"
            ;;
        arm64-v8a)
            printf '%s\n' "aarch64"
            ;;
        *)
            die "Unsupported ANDROID_ABI: ${1}"
            ;;
    esac
}

host_cpu_for_abi() {
    host_cpu_family_for_abi "$1"
}

prefix_dir_for_abi() {
    local abi
    abi="$(normalize_android_abi "$1")"
    printf '%s\n' "${OUT_DIR}/prefixes/android-${abi}"
}

build_dir_for_component() {
    local component="$1"
    local abi
    abi="$(normalize_android_abi "$2")"
    printf '%s\n' "${OUT_DIR}/build/${component}-${abi}"
}

dist_dir_for_abi() {
    local abi
    abi="$(normalize_android_abi "$1")"
    printf '%s\n' "${DIST_ROOT}/android-${abi}"
}

pkgconfig_libdir_for_prefix() {
    local prefix="$1"
    printf '%s\n' "${prefix}/lib/pkgconfig:${prefix}/share/pkgconfig"
}

host_build_triplet() {
    if command -v gcc >/dev/null 2>&1; then
        gcc -dumpmachine
    elif command -v cc >/dev/null 2>&1; then
        cc -dumpmachine
    else
        printf '%s\n' "x86_64-pc-linux-gnu"
    fi
}

normalize_qemu_target() {
    case "${1}" in
        *-linux-user)
            printf '%s\n' "$1"
            ;;
        *)
            die "Unsupported QEMU target: ${1}"
            ;;
    esac
}

qemu_binary_for_target() {
    local target
    target="$(normalize_qemu_target "$1")"
    printf '%s\n' "qemu-${target%-linux-user}"
}

default_jobs() {
    if command -v nproc >/dev/null 2>&1; then
        nproc
    else
        printf '%s\n' "1"
    fi
}

setup_android_env() {
    NDK="${NDK:-${DEFAULT_NDK}}"
    ANDROID_API="${ANDROID_API:-${DEFAULT_ANDROID_API}}"
    ANDROID_ABI="$(normalize_android_abi "${ANDROID_ABI:-x86_64}")"
    ANDROID_TRIPLE="$(android_triple_for_abi "${ANDROID_ABI}")"

    [[ -n "${NDK}" ]] || die "NDK is not set. Export NDK or pass --ndk /path/to/android-ndk."

    local tool_dir="${NDK}/toolchains/llvm/prebuilt/linux-x86_64/bin"
    local clang_prefix="${ANDROID_TRIPLE}${ANDROID_API}"

    for tool in \
        "${tool_dir}/${clang_prefix}-clang" \
        "${tool_dir}/${clang_prefix}-clang++" \
        "${tool_dir}/llvm-ar" \
        "${tool_dir}/llvm-nm" \
        "${tool_dir}/llvm-ranlib" \
        "${tool_dir}/llvm-strip" \
        "${tool_dir}/llvm-objcopy" \
        "${tool_dir}/llvm-readelf" \
        "${tool_dir}/ld.lld"; do
        [[ -x "${tool}" ]] || die "Missing required tool: ${tool}"
    done

    export NDK
    export ANDROID_API
    export ANDROID_ABI
    export ANDROID_TRIPLE
    export TOOLCHAIN_BIN_DIR="${tool_dir}"
    export CC="${tool_dir}/${clang_prefix}-clang"
    export CXX="${tool_dir}/${clang_prefix}-clang++"
    export AR="${tool_dir}/llvm-ar"
    export NM="${tool_dir}/llvm-nm"
    export RANLIB="${tool_dir}/llvm-ranlib"
    export STRIP="${tool_dir}/llvm-strip"
    export OBJCOPY="${tool_dir}/llvm-objcopy"
    export READELF="${tool_dir}/llvm-readelf"
    export LD="${tool_dir}/ld.lld"
    export AS="${CC}"
    export SYSROOT="${NDK}/toolchains/llvm/prebuilt/linux-x86_64/sysroot"
}

run_make() {
    local jobs="${JOBS:-$(default_jobs)}"
    make -j"${jobs}" "$@"
}

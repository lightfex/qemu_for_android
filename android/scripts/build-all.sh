#!/bin/bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

usage() {
    cat <<'EOF'
Usage:
  android/scripts/build-all.sh --abi x86_64 --ndk /path/to/android-ndk --qemu-target aarch64-linux-user
  android/scripts/build-all.sh --abi all --ndk /path/to/android-ndk --qemu-target arm-linux-user,aarch64-linux-user,x86_64-linux-user --skip-adb

Required:
  --abi ABI             Android host ABI, can be repeated
                        Supported: x86_64, arm64-v8a, aarch64, all
  --ndk PATH            Android NDK path
  --qemu-target TARGET  QEMU target list, supports comma-separated *-linux-user targets

Optional:
  --api LEVEL           Android API level, default 28
  --skip-adb            Skip adb validation
  --adb-abi ABI         When building multiple ABIs, validate one selected ABI
  --adb-target TARGET   When building multiple qemu-user targets, validate one selected target
  --guest PATH          Optional guest ELF to run on device
  --serial SERIAL       adb serial, required unless ADB_SERIAL is set
  --skip-guest-build    Do not auto-build the sample guest when --guest is absent
EOF
}

declare -a abi_args=()
android_api="${DEFAULT_ANDROID_API}"
ndk_path=""
qemu_target="${DEFAULT_QEMU_TARGET}"
skip_adb="0"
adb_abi=""
adb_target=""
guest_path=""
serial="${ADB_SERIAL:-${DEFAULT_ADB_SERIAL}}"
skip_guest_build="0"
declare -a qemu_targets=()

append_qemu_targets() {
    local raw="$1"
    local item
    local -a split_items=()

    IFS=',' read -r -a split_items <<< "${raw}"
    for item in "${split_items[@]}"; do
        [[ -n "${item}" ]] && qemu_targets+=("${item}")
    done
}

append_abi_arg() {
    local raw="$1"
    local item
    local -a split_items=()

    IFS=',' read -r -a split_items <<< "${raw}"
    for item in "${split_items[@]}"; do
        case "${item}" in
            all)
                abi_args+=("x86_64" "arm64-v8a")
                ;;
            "")
                ;;
            *)
                abi_args+=("${item}")
                ;;
        esac
    done
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --abi)
            append_abi_arg "${2:-}"
            shift 2
            ;;
        --api)
            android_api="${2:-}"
            shift 2
            ;;
        --ndk)
            ndk_path="${2:-}"
            shift 2
            ;;
        --qemu-target)
            qemu_target="${2:-}"
            append_qemu_targets "${qemu_target}"
            shift 2
            ;;
        --skip-adb)
            skip_adb="1"
            shift
            ;;
        --adb-abi)
            adb_abi="${2:-}"
            shift 2
            ;;
        --adb-target)
            adb_target="${2:-}"
            shift 2
            ;;
        --guest)
            guest_path="${2:-}"
            shift 2
            ;;
        --serial)
            serial="${2:-}"
            shift 2
            ;;
        --skip-guest-build)
            skip_guest_build="1"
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

if [[ "${#abi_args[@]}" -eq 0 || -z "${ndk_path}" || -z "${qemu_target}" ]]; then
    usage >&2
    exit 1
fi

if [[ "${#qemu_targets[@]}" -eq 0 ]]; then
    append_qemu_targets "${qemu_target}"
fi

declare -A selected_abi_map=()
declare -a selected_abis=()
declare -A selected_target_map=()
declare -a selected_targets=()

for abi in "${abi_args[@]}"; do
    normalized_abi="$(normalize_android_abi "${abi}")"
    if [[ -z "${selected_abi_map[${normalized_abi}]:-}" ]]; then
        selected_abi_map["${normalized_abi}"]=1
        selected_abis+=("${normalized_abi}")
    fi
done

for qemu_target_item in "${qemu_targets[@]}"; do
    normalized_target="$(normalize_qemu_target "${qemu_target_item}")"
    if [[ -z "${selected_target_map[${normalized_target}]:-}" ]]; then
        selected_target_map["${normalized_target}"]=1
        selected_targets+=("${normalized_target}")
    fi
done

if [[ -n "${adb_abi}" ]]; then
    adb_abi="$(normalize_android_abi "${adb_abi}")"
fi

if [[ -n "${adb_target}" ]]; then
    adb_target="$(normalize_qemu_target "${adb_target}")"
fi

for android_abi in "${selected_abis[@]}"; do
    export NDK="${ndk_path}"
    export ANDROID_API="${android_api}"
    export ANDROID_ABI="${android_abi}"
    export TARGET_LIST="${qemu_target}"

    echo "=== Building ABI: ${ANDROID_ABI} ==="
    bash "${SCRIPT_DIR}/build-glib.sh"
    bash "${SCRIPT_DIR}/build-qemu-user.sh"
done

validation_target="${adb_target:-}"
if [[ -z "${validation_target}" && "${#selected_targets[@]}" -eq 1 ]]; then
    validation_target="${selected_targets[0]}"
fi

if [[ -z "${guest_path}" && "${skip_guest_build}" != "1" && "${validation_target}" == "aarch64-linux-user" ]]; then
    guest_path="$(bash "${SCRIPT_DIR}/build-aarch64-guest.sh")"
fi

if [[ "${skip_adb}" == "1" ]]; then
    echo "Skipping adb validation."
    exit 0
fi

if [[ "${#selected_abis[@]}" -gt 1 && -z "${adb_abi}" ]]; then
    echo "Multiple ABIs were built. Skipping adb validation."
    echo "Use --adb-abi <x86_64|arm64-v8a> to validate one selected ABI."
    exit 0
fi

if [[ "${#selected_targets[@]}" -gt 1 && -z "${adb_target}" ]]; then
    echo "Multiple qemu-user targets were built. Skipping adb validation."
    echo "Use --adb-target <target>-linux-user to validate one selected target."
    exit 0
fi

if [[ -n "${adb_abi}" && -z "${selected_abi_map[${adb_abi}]:-}" ]]; then
    die "--adb-abi ${adb_abi} was not included in the selected build ABIs."
fi

if [[ -n "${validation_target}" && -z "${selected_target_map[${validation_target}]:-}" ]]; then
    die "--adb-target ${validation_target} was not included in the selected qemu targets."
fi

validation_abi="${adb_abi:-${selected_abis[0]}}"
validation_target="${validation_target:-${selected_targets[0]}}"
dist_dir="$(dist_dir_for_abi "${validation_abi}")"
qemu_bin="${dist_dir}/$(qemu_binary_for_target "${validation_target}")"
lib_dir="${dist_dir}/lib"

adb_args=(
    --qemu "${qemu_bin}"
    --libdir "${lib_dir}"
)

if [[ -n "${serial}" ]]; then
    adb_args+=(--serial "${serial}")
fi

if [[ -n "${guest_path}" ]]; then
    adb_args+=(--guest "${guest_path}")
fi

bash "${SCRIPT_DIR}/adb-run-android-qemu-user.sh" "${adb_args[@]}"

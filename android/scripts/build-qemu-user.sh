#!/bin/bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

usage() {
    cat <<'EOF'
Usage:
  android/scripts/build-qemu-user.sh [BUILD_DIR]

Environment variables:
  NDK            Android NDK path, required unless exported by caller
  ANDROID_API    Android API level, default 28
  ANDROID_ABI    Android ABI, default x86_64
  TARGET_LIST    QEMU target list, supports comma-separated *-linux-user targets
  DIST_ROOT      Output root for packaged binaries and libraries, default dist/
  PACKAGE_OUTPUT If set to 0, skip copying binaries and shared libraries to dist/
  PREFIX         Install prefix containing Android target pkg-config files
  CONFIGURE_ONLY If set to 1, only run configure
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    usage
    exit 0
fi

bash "${SCRIPT_DIR}/ensure-submodules.sh"
bash "${SCRIPT_DIR}/apply-qemu-patches.sh"
bash "${SCRIPT_DIR}/prepare-qemu-subprojects.sh"
setup_android_env
ensure_command ninja

prefix="${PREFIX:-$(prefix_dir_for_abi "${ANDROID_ABI}")}"
build_dir="${1:-$(build_dir_for_component qemu-user "${ANDROID_ABI}")}"
target_list="${TARGET_LIST:-${DEFAULT_QEMU_TARGET}}"
package_output="${PACKAGE_OUTPUT:-1}"
dist_dir="$(dist_dir_for_abi "${ANDROID_ABI}")"
declare -a ninja_targets=()
declare -A selected_target_map=()
declare -a selected_targets=()
IFS=',' read -r -a target_items <<< "${target_list}"

for target_item in "${target_items[@]}"; do
    [[ -n "${target_item}" ]] || continue
    normalized_target="$(normalize_qemu_target "${target_item}")"
    if [[ -z "${selected_target_map[${normalized_target}]:-}" ]]; then
        selected_target_map["${normalized_target}"]=1
        selected_targets+=("${normalized_target}")
        ninja_targets+=("$(qemu_binary_for_target "${normalized_target}")")
    fi
done

[[ "${#ninja_targets[@]}" -gt 0 ]] || die "TARGET_LIST did not contain any valid *-linux-user targets."

[[ -f "${prefix}/lib/pkgconfig/glib-2.0.pc" || -f "${prefix}/share/pkgconfig/glib-2.0.pc" ]] || \
    die "Missing glib-2.0.pc under ${prefix}. Run android/scripts/build-glib.sh first."

mkdir -p "${build_dir}"

export PKG_CONFIG="${SCRIPT_DIR}/android-pkg-config.sh"
export ANDROID_PKG_CONFIG_LIBDIR="$(pkgconfig_libdir_for_prefix "${prefix}")"

configure_args=(
    "--disable-download"
    "--without-default-features"
    "--target-list=${target_list}"
    "--disable-system"
    "--disable-tools"
    "--disable-docs"
    "--enable-tcg"
    "--enable-fdt=internal"
    "--with-coroutine=sigaltstack"
    "-Dcapstone=disabled"
    "-Dlibvduse=disabled"
    "-Dslirp=disabled"
    "-Dvhost_user=disabled"
)

(
    cd "${build_dir}"
    "${THIRD_PARTY_DIR}/qemu/configure" "${configure_args[@]}"
)

if [[ "${CONFIGURE_ONLY:-0}" == "1" ]]; then
    echo "Configure completed. Skipping ninja because CONFIGURE_ONLY=1."
    exit 0
fi

echo "Building qemu-user frontends: ${ninja_targets[*]}"
ninja -C "${build_dir}" "${ninja_targets[@]}"

if [[ "${package_output}" == "0" ]]; then
    echo "Skipping dist packaging because PACKAGE_OUTPUT=0."
    exit 0
fi

[[ -d "${prefix}/lib" ]] || die "Expected shared library directory not found: ${prefix}/lib"

mkdir -p "${dist_dir}"
rm -f "${dist_dir}"/qemu-*

echo "Packaging qemu-user binaries into ${dist_dir}"
for ninja_target in "${ninja_targets[@]}"; do
    [[ -f "${build_dir}/${ninja_target}" ]] || die "Expected built binary not found: ${build_dir}/${ninja_target}"
    cp -f "${build_dir}/${ninja_target}" "${dist_dir}/${ninja_target}"
done

echo "Refreshing packaged libraries in ${dist_dir}/lib"
rm -rf "${dist_dir}/lib"
mkdir -p "${dist_dir}/lib"
cp -a "${prefix}/lib/." "${dist_dir}/lib/"

#!/bin/bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

usage() {
    cat <<'EOF'
Usage:
  android/scripts/build-glib.sh [BUILD_DIR]

Environment variables:
  NDK          Android NDK path, required unless exported by caller
  ANDROID_API  Android API level, default 28
  ANDROID_ABI  Android ABI, default x86_64
  PREFIX       Install prefix, default out/prefixes/android-<abi>
  SETUP_ONLY   If set to 1, only run meson setup
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    usage
    exit 0
fi

bash "${SCRIPT_DIR}/ensure-submodules.sh"
setup_android_env
ensure_command meson
ensure_command ninja

prefix="${PREFIX:-$(prefix_dir_for_abi "${ANDROID_ABI}")}"
build_dir="${1:-$(build_dir_for_component glib "${ANDROID_ABI}")}"
cross_file="${build_dir}/android-cross.ini"

bash "${SCRIPT_DIR}/build-zlib.sh"
bash "${SCRIPT_DIR}/build-libffi.sh"
bash "${SCRIPT_DIR}/build-pcre2.sh"

git -C "${THIRD_PARTY_DIR}/glib" submodule update --init --recursive
ln -sfn ../../proxy-libintl "${THIRD_PARTY_DIR}/glib/subprojects/proxy-libintl-0.5"

mkdir -p "${build_dir}" "${prefix}"

export ANDROID_PKG_CONFIG_LIBDIR="$(pkgconfig_libdir_for_prefix "${prefix}")"

cat > "${cross_file}" <<EOF
[constants]
ndk_path = '${NDK}'
android_api = '${ANDROID_API}'
toolchain = ndk_path / 'toolchains/llvm/prebuilt/linux-x86_64'

[host_machine]
system = 'android'
cpu_family = '$(host_cpu_family_for_abi "${ANDROID_ABI}")'
cpu = '$(host_cpu_for_abi "${ANDROID_ABI}")'
endian = 'little'

[properties]
needs_exe_wrapper = true

[binaries]
c = '${CC}'
cpp = '${CXX}'
ar = '${AR}'
nm = '${NM}'
ranlib = '${RANLIB}'
strip = '${STRIP}'
pkg-config = ['/bin/bash', '${SCRIPT_DIR}/android-pkg-config.sh']
EOF

setup_cmd=(
    meson
    setup
    "${build_dir}"
    "${THIRD_PARTY_DIR}/glib"
    "--cross-file=${cross_file}"
    "--prefix=${prefix}"
    "--wrap-mode=nodownload"
    "-Ddefault_library=shared"
    "-Dtests=false"
    "-Dinstalled_tests=false"
    "-Ddocumentation=false"
    "-Dman-pages=disabled"
    "-Dintrospection=disabled"
    "-Dnls=disabled"
    "-Dsysprof=disabled"
    "-Dselinux=disabled"
    "-Dlibmount=disabled"
    "-Dxattr=false"
    "-Dglib_debug=disabled"
)

if [[ -f "${build_dir}/build.ninja" ]]; then
    setup_cmd+=(--reconfigure)
fi

"${setup_cmd[@]}"

if [[ "${SETUP_ONLY:-0}" == "1" ]]; then
    echo "meson setup completed. Skipping compile/install because SETUP_ONLY=1."
    exit 0
fi

meson compile -C "${build_dir}"
meson install -C "${build_dir}"

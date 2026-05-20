#!/bin/bash

set -euo pipefail

die() {
    echo "$*" >&2
    exit 1
}

usage() {
    cat <<'EOF'
Usage:
  android/scripts/adb-run-android-qemu-user.sh --qemu PATH [options]

Options:
  --qemu PATH         Local path to qemu-aarch64 binary
  --guest PATH        Optional local path to guest ELF to run
  --guest-arg ARG     Guest argument, can be passed multiple times
  --libdir PATH       Optional local directory of host shared libraries to push
  --serial SERIAL     adb serial, required unless ADB_SERIAL is set
  --remote-dir PATH   Remote working directory, default /data/local/tmp/qemu-user
EOF
}

serial="${ADB_SERIAL:-}"
remote_dir="${REMOTE_DIR:-/data/local/tmp/qemu-user}"
qemu_path=""
guest_path=""
libdir=""
guest_args=()

while [[ $# -gt 0 ]]; do
    case "$1" in
        --qemu)
            qemu_path="${2:-}"
            shift 2
            ;;
        --guest)
            guest_path="${2:-}"
            shift 2
            ;;
        --guest-arg)
            guest_args+=("${2:-}")
            shift 2
            ;;
        --libdir)
            libdir="${2:-}"
            shift 2
            ;;
        --serial)
            serial="${2:-}"
            shift 2
            ;;
        --remote-dir)
            remote_dir="${2:-}"
            shift 2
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

[[ -n "${qemu_path}" ]] || die "--qemu is required."
[[ -f "${qemu_path}" ]] || die "qemu binary not found: ${qemu_path}"
[[ -n "${serial}" ]] || die "--serial is required or set ADB_SERIAL."

if [[ -n "${guest_path}" ]]; then
    [[ -f "${guest_path}" ]] || die "guest binary not found: ${guest_path}"
fi

if [[ -n "${libdir}" ]]; then
    [[ -d "${libdir}" ]] || die "library directory not found: ${libdir}"
fi

adb_cmd=(adb -s "${serial}")
qemu_name="$(basename "${qemu_path}")"
guest_name=""

if [[ -n "${guest_path}" ]]; then
    guest_name="$(basename "${guest_path}")"
fi

"${adb_cmd[@]}" shell "mkdir -p '${remote_dir}'"

"${adb_cmd[@]}" push "${qemu_path}" "${remote_dir}/${qemu_name}" >/dev/null
"${adb_cmd[@]}" shell "chmod 755 '${remote_dir}/${qemu_name}'"

if [[ -n "${libdir}" ]]; then
    "${adb_cmd[@]}" shell "rm -rf '${remote_dir}/lib' && mkdir -p '${remote_dir}/lib'"
    "${adb_cmd[@]}" push "${libdir}/." "${remote_dir}/lib/" >/dev/null
fi

if [[ -n "${guest_path}" ]]; then
    "${adb_cmd[@]}" push "${guest_path}" "${remote_dir}/${guest_name}" >/dev/null
    "${adb_cmd[@]}" shell "chmod 755 '${remote_dir}/${guest_name}'"
fi

remote_env=()
if [[ -n "${libdir}" ]]; then
    remote_env+=("export LD_LIBRARY_PATH='${remote_dir}/lib'")
fi
remote_env+=("cd '${remote_dir}'")

"${adb_cmd[@]}" shell "$(printf '%s; ' "${remote_env[@]}")'./${qemu_name}' --help"

if [[ -n "${guest_path}" ]]; then
    quoted_guest_args=""
    for arg in "${guest_args[@]}"; do
        quoted_guest_args="${quoted_guest_args} '$(printf "%s" "${arg}" | sed "s/'/'\\\\''/g")'"
    done
    "${adb_cmd[@]}" shell "$(printf '%s; ' "${remote_env[@]}")'./${qemu_name}' './${guest_name}'${quoted_guest_args}"
fi

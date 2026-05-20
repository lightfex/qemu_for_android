#!/bin/bash

set -euo pipefail

usage() {
    cat <<'EOF'
Usage:
  android/scripts/android-pkg-config.sh [pkg-config-args...]

Environment variables:
  ANDROID_PKG_CONFIG_LIBDIR
      Colon-separated pkg-config search path for Android target libraries.

  ANDROID_PKG_CONFIG_SYSROOT_DIR
      Optional sysroot prefix used by pkg-config.
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    usage
    exit 0
fi

if [[ -z "${ANDROID_PKG_CONFIG_LIBDIR:-}" ]]; then
    echo "ANDROID_PKG_CONFIG_LIBDIR is not set." >&2
    exit 1
fi

export PKG_CONFIG_DIR=
export PKG_CONFIG_PATH=
export PKG_CONFIG_LIBDIR="${ANDROID_PKG_CONFIG_LIBDIR}"

if [[ -n "${ANDROID_PKG_CONFIG_SYSROOT_DIR:-}" ]]; then
    export PKG_CONFIG_SYSROOT_DIR="${ANDROID_PKG_CONFIG_SYSROOT_DIR}"
else
    unset PKG_CONFIG_SYSROOT_DIR
fi

exec pkg-config "$@"

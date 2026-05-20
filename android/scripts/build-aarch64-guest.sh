#!/bin/bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

ensure_command aarch64-linux-gnu-as
ensure_command aarch64-linux-gnu-ld

guest_dir="${OUT_DIR}/guest/aarch64-linux"
guest_obj="${guest_dir}/hello-aarch64-linux.o"
guest_bin="${guest_dir}/hello-aarch64-linux"

mkdir -p "${guest_dir}"

aarch64-linux-gnu-as \
    -o "${guest_obj}" \
    "${ANDROID_DIR}/tests/hello-aarch64-linux.S"

aarch64-linux-gnu-ld -nostdlib -static \
    -o "${guest_bin}" \
    "${guest_obj}"

printf '%s\n' "${guest_bin}"

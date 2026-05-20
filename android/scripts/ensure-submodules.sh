#!/bin/bash

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

ensure_command git

git -C "${PROJECT_ROOT}" submodule sync --recursive
git -C "${PROJECT_ROOT}" submodule update --init \
    third_party/qemu \
    third_party/glib \
    third_party/dtc \
    third_party/keycodemapdb \
    third_party/berkeley-softfloat-3 \
    third_party/berkeley-testfloat-3 \
    third_party/pcre2 \
    third_party/proxy-libintl \
    third_party/libffi \
    third_party/zlib

git -C "${THIRD_PARTY_DIR}/glib" submodule update --init --recursive subprojects/gvdb

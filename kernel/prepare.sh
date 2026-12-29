#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail
cd "$(dirname "$0")/../.deps"
work=${IH_WORK:-/Volumes/iHarmonyBuild}
test -d "$work" && test ! -e "$work/src" && test ! -e "$work/out" || {
    echo 'Set IH_WORK to an existing, clean case-sensitive build directory.' >&2
    exit 1
}
test "$(git -C Kernarium rev-parse HEAD)" = 4c56c337e5f5ab658e9fe49706e817cba2ffb61d
get() {
    if ! test -s "$1"; then
        curl --fail --location --retry 4 "$2" -o "$1.part"
        mv "$1.part" "$1"
    fi
}
get linux.tar.xz https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.18.67.tar.xz
oh=https://raw.githubusercontent.com/eclipse-oniro-mirrors/kernel_linux_6.6/79226fb0ba80507889754ada4214e93fc4df4ea7
for name in Kconfig Makefile access_tokenid.c access_tokenid.h; do
    get "oh-$name" "$oh/drivers/accesstokenid/$name"
done
get oh-binder.c "$oh/drivers/android/binder.c"
get oh-binder.h "$oh/include/uapi/linux/android/binder.h"
get ash.patch https://raw.githubusercontent.com/eclipse-oniro4openharmony/device_board_oniro/v7.0.7/emulator/kernel/patch/linux-6.6/kernel_patch/0002-drivers_staging_android.patch
mkdir -p elf/include
get elf/include/elf.h https://raw.githubusercontent.com/bminor/glibc/glibc-2.42/elf/elf.h
shasum -a 256 -c ../kernel/SHA256SUMS
base=$PWD/Kernarium/kernel
scripts=$PWD/../kernel
mkdir "$work/src" "$work/out"
tar xf linux.tar.xz -C "$work/src" --strip-components=1
cd "$work/src"
for d in "$base/common/patches" "$base/mainline-6.18/patches/series"; do
    while read -r kind file; do
        if [[ $kind = patch ]]; then git apply --whitespace=nowarn "$d/$file"; fi
    done < "$d/series.tsv"
done
for step in port ashmem display camera; do python3 "$scripts/$step.py"; done

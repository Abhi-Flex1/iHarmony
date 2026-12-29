#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
set -eu
cd "$(dirname "$0")/../.deps"
ROOT_DIR=$PWD/Kernarium
LINE_ROOT=$ROOT_DIR/kernel/mainline-6.18
BUILD_DIR=${IH_WORK:-/Volumes/iHarmonyBuild}/out
SOURCE_DIR=${IH_WORK:-/Volumes/iHarmonyBuild}/src
export PATH="/opt/homebrew/opt/llvm/bin:/opt/homebrew/opt/gnu-sed/libexec/gnubin:/opt/homebrew/opt/coreutils/libexec/gnubin:$PATH"
UML_KERNEL_HOST_TOOLS_PREFIX=$PWD/elf
UML_KERNEL_LLVM=1
source "$LINE_ROOT/build/toolchain/darwin.env"
eval "$(sed -n '/^run_make() {/,/^}/p' "$LINE_ROOT/build/build-kernel.sh")"
if [ ! -f "$BUILD_DIR/.config" ]; then
    cp "$ROOT_DIR"/.build/kernel/artifacts/android-*/kernel/config "$BUILD_DIR/.config"
    "$SOURCE_DIR/scripts/config" --file "$BUILD_DIR/.config" -d DEBUG_INFO_BTF -e DEBUG_INFO_NONE -e ACCESS_TOKENID -d DEBUG_INFO_DWARF5 -e DRM_VKMS -e FB_DEVICE
fi
run_make olddefconfig
run_make -j8 "$@"
cp "$BUILD_DIR/vmlinux" "$PWD/vmlinux-oh"

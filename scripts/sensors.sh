#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail
cd "$(dirname "$0")/.."
d=/opt/homebrew/opt/e2fsprogs/sbin/debugfs
for file in /system/lib/ld-musl-aarch64.so.1 /system/lib64/chipset-sdk-sp/libbegetutil.z.so; do
    "$d" -R "dump $file .deps/${file##*/}" .deps/guest/system.img
done
/opt/homebrew/opt/llvm/bin/clang --target=aarch64-linux-musl --ld-path=/opt/homebrew/opt/lld/bin/ld.lld -nostdlib -pie -Os -fno-stack-protector -Wl,-e,_start,--dynamic-linker=/lib/ld-musl-aarch64.so.1,--allow-shlib-undefined -o .deps/ih-sensors src/guest-sensors.c .deps/libbegetutil.z.so .deps/ld-musl-aarch64.so.1
/opt/homebrew/opt/llvm/bin/clang --target=aarch64-linux-musl --ld-path=/opt/homebrew/opt/lld/bin/ld.lld -nostdlib -pie -Os -fno-stack-protector -Wl,-e,_start,--dynamic-linker=/lib/ld-musl-aarch64.so.1 -o .deps/ih-quota src/guest-quota.c .deps/ld-musl-aarch64.so.1

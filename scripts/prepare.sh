#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .deps
cd .deps
if [[ ! -d Kernarium ]]; then
    git clone --filter=blob:none --no-checkout https://github.com/imxieyi/Kernarium.git
    git -C Kernarium checkout --detach 4c56c337e5f5ab658e9fe49706e817cba2ffb61d
fi
test "$(git -C Kernarium rev-parse HEAD)" = 4c56c337e5f5ab658e9fe49706e817cba2ffb61d
fetch() {
    if [[ ! -f "$1" ]]; then
        curl --fail --location --retry 4 "$2" -o "$1.part"
        mv "$1.part" "$1"
    fi
    echo "$3  $1" | shasum -a 256 -c -
}
release=https://github.com/imxieyi/Kernarium/releases/download/andarium-1.4
fetch kernel.tar.gz "$release/android-6.18-arm64-4k-20261223-kcrc3-android-arm64.tar.gz" 83081b118896735d94521fcd9c3237f44669f82da021d7c3137fd4c2e6dfd76a
mkdir -p Kernarium/.build/kernel/artifacts
tar xf kernel.tar.gz -C Kernarium/.build/kernel/artifacts
fetch oniro.zip https://github.com/eclipse-oniro4openharmony/device_board_oniro/releases/download/v7.0.7/oniro_emulator_arm64.zip 8f7b373fc3068bb37ab3cc09fa1b2661bee9434503c5e53afba47fcabecafcb3
unzip -oq oniro.zip images/ramdisk.img
python3 ../scripts/ramdisk.py
unzip -op oniro.zip images/vendor.img > guest/vendor.img
python3 ../scripts/patch.py
if [[ "${1:-}" = device ]]; then
    fetch Andarium.ipa "$release/Andarium-1.4-27.ipa" ae05d8d8f17a6c5afa3148ec611a6e625a6dd6acea8bfbb55a814d9e16a8dbd5
    unzip -oq Andarium.ipa 'Payload/Andarium.app/Frameworks/*' -x '*UmlArm64Aot*'
fi
cd ..
python3 scripts/pack.py

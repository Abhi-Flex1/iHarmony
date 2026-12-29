#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail
cd "$(dirname "$0")/.."
python3 scripts/camera.py
case "$1" in
    simulator) sdk=iphonesimulator; target=arm64-apple-ios26.0-simulator; preset=ios-simulator; obj=sim; app=build/Simulator/iHarmony.app ;;
    device) sdk=iphoneos; target=arm64-apple-ios26.0; preset=ios-device; obj=phone; app=build/Device/Payload/iHarmony.app ;;
    *) exit 64 ;;
esac
obj="$obj-oh"
test -f .deps/oniro.h || { echo "Run python3 scripts/aot.py first"; exit 1; }
kernel=${IH_KERNEL:-.deps/vmlinux-oh}
test -s "$kernel" || { echo "Build the OpenHarmony kernel or set IH_KERNEL to a carrier ELF"; exit 1; }
extra=(-DUML_BUILD_GPU=OFF)
targets=(uml_emulator uml_arm64_aot_framework)
if [[ "$sdk" == iphoneos ]]; then
    prefix=.deps/Kernarium-OH/.build/dependencies/apple-gpu-vulkan-experiment/ios-device-arm64
    test -d "$prefix/Frameworks" || bash scripts/gpu.sh
    test -d .deps/Kernarium-OH/.build/dependencies/ios-device-arm64/network || bash scripts/network.sh
    extra=(-DUML_BUILD_GPU=ON -DUML_BUILD_AUDIO=ON -DUML_BUILD_NETWORK_PROVIDER=ON -DIH_ROOT="$PWD" -DIH_KERNEL="$(realpath "$kernel")" -DCMAKE_PROJECT_INCLUDE="$PWD/scripts/device.cmake")
    targets+=(ih_device)
fi
(cd .deps/Kernarium-OH && cmake --preset "$preset" -B "../$obj" -DUML_AOT_ARTIFACT="$PWD/../oh-artifact" -DUML_BUILD_KERNEL_RUNNER=ON -DUML_KERNEL_PRODUCT=android-17 "${extra[@]}")
cmake --build ".deps/$obj" --target "${targets[@]}" -j5
mkdir -p "$app/Frameworks"
rsync -a ".deps/$obj/lib/UmlArm64Aot.framework" "$app/Frameworks/"
cp .deps/oh-artifact/licences.json "$app/AOT-licences.json"
python3 scripts/metadata.py "$app"
swift scripts/icon.swift "$app"
rsync -a build/Payload/iHarmony.app/Guest/ "$app/Guest/"
lib=.deps/$obj/darwin/emulator/libuml_emulator.a
if [[ "$sdk" == iphoneos ]]; then
    cp ".deps/$obj/ih_device" "$app/iHarmony"
    for name in MesaEGL MesaGallium KosmicKrisp; do
        rsync -a "$prefix/Frameworks/$name.framework" "$app/Frameworks/"
        codesign -fs - --timestamp=none "$app/Frameworks/$name.framework"
    done
else
xcrun --sdk "$sdk" clang -target "$target" -isysroot "$(xcrun --sdk "$sdk" --show-sdk-path)" -I.deps/Kernarium/darwin/api/include -include .deps/oniro.h -F"$app/Frameworks" -framework UmlArm64Aot -Wl,-rpath,@executable_path/Frameworks -fobjc-arc -O3 src/main.m -lc++ -lz -lcompression -framework QuartzCore -framework UIKit -framework Foundation -framework CoreMedia -framework AVFoundation -framework CoreVideo -framework VideoToolbox -framework CoreGraphics -framework IOSurface -framework Accelerate -framework Metal -framework Security -Wl,-export_dynamic,-force_load,"$lib",-sectcreate,__TEXT,__uml_elf,"$kernel",-sectalign,__TEXT,__uml_elf,0x4000 -o "$app/iHarmony"
fi
codesign -fs - --timestamp=none "$app"
codesign --verify --deep --strict --verbose=2 "$app"

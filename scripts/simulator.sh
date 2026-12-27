#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Experimental. Run on a Mac with full Xcode and an installed arm64 simulator.
set -eu
cd "$(dirname "$0")/.."
: "${UDID:?Set UDID to a booted iPhone simulator from xcrun simctl list devices}"
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path)
(cd .deps/Kernarium && cmake --preset ios-simulator -B ../sim -DUML_BUILD_KERNEL_RUNNER=ON -DUML_KERNEL_PRODUCT=android-17)
cmake --build .deps/sim --target uml_emulator -j5
app=build/Simulator/iHarmony.app
mkdir -p "$app"
python3 scripts/metadata.py
cp build/Payload/iHarmony.app/Info.plist "$app/"
plutil -replace CFBundleSupportedPlatforms.0 -string iPhoneSimulator "$app/Info.plist"
cp -R build/Payload/iHarmony.app/Guest "$app/"
lib=$(find .deps/sim -name libuml_emulator.a |head -1)
kernel=$(echo .deps/Kernarium/.build/kernel/artifacts/*/kernel/vmlinux)
xcrun clang -target arm64-apple-ios26.0-simulator -isysroot "$sdk" -I.deps/Kernarium/darwin/api/include -fobjc-arc src/main.m -lc++ -lz -lcompression -framework UIKit -framework Foundation -framework CoreMedia -framework AVFoundation -framework CoreVideo -framework VideoToolbox -framework CoreGraphics -framework IOSurface -framework Accelerate -framework Metal -framework Security -Wl,-export_dynamic,-force_load,"$lib",-sectcreate,__TEXT,__uml_elf,"$kernel",-sectalign,__TEXT,__uml_elf,0x4000 -o "$app/iHarmony"
codesign -fs - "$app"
xcrun simctl install "$UDID" "$app"
xcrun simctl launch "$UDID" dev.abhiflex1.iharmony

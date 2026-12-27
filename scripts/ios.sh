#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
app=build/Payload/iHarmony.app
fw=$app/Frameworks
mkdir -p "$fw"
sdk="${SDKROOT:-$PWD/.deps/ios/iPhoneOS16.5.sdk}"
cp -R .deps/Payload/Andarium.app/Frameworks/*.framework "$fw/"
cc=(clang -target arm64-apple-ios26.0 -isysroot "$sdk" -I.deps/Kernarium/darwin/api/include)
aot=UmlArm64Aot.framework/UmlArm64Aot
mkdir -p "$fw/UmlArm64Aot.framework"
"${cc[@]}" -dynamiclib src/NoAOT.S -install_name "@rpath/$aot" -o "$fw/$aot"
"${cc[@]}" -fobjc-arc src/main.m -framework UIKit -framework Foundation -F"$fw" -framework KRuntime_Android_6_18_4K -Wl,-rpath,@executable_path/Frameworks -lz -o "$app/iHarmony"
python3 scripts/metadata.py
swift scripts/icon.swift
test -s "$app/Guest/system.img.gz"
for framework in "$fw"/*.framework; do
    chmod +x "$framework/$(basename "$framework" .framework)"
    codesign -fs - --timestamp=none "$framework"
done
codesign -fs - --timestamp=none "$app"
codesign --verify --deep --strict --verbose=2 "$app"
(cd build && zip -q -0 -r -X iHarmony.tmp.zip Payload && mv iHarmony.tmp.zip ../iHarmony-0.1.ipa)
unzip -tq iHarmony-0.1.ipa
shasum -a256 iHarmony-0.1.ipa >iHarmony-0.1.ipa.sha256

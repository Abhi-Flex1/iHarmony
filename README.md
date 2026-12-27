# iHarmony

Experimental OpenHarmony 7.0 ARM64 guest on iPhone using [Kernarium](https://github.com/imxieyi/Kernarium) from Andarium 1.4. The native User-Mode Linux kernel runs guest userspace with the gadgets interpreter. Android AOT translations are disabled and no debugger or JIT entitlement is requested. No UTM or QEMU runtime.

**Status** · Recovery shell verified on Apple silicon macOS. System init mounts system, vendor and data, then service registration fails. No working graphical shell, touch, HAP launch, audio or networking. The iPhone app and zContainer install have not been tested. See [test evidence](evidence/) and [cloud handoff](DEVIN.md).

## Design

- [Oniro v7.0.7](https://github.com/eclipse-oniro4openharmony/device_board_oniro/releases/tag/v7.0.7) supplies OpenHarmony 7.0 userspace. Its machine kernel is unused. The initramfs gains a separate recovery entry point. The vendor patch maps userdata to UML's ubdd and replaces three emulator-specific pre-init commands with Binder filesystem setup. This is specific to the pinned image.
- [Andarium 1.4](https://github.com/imxieyi/Kernarium/releases/tag/andarium-1.4) supplies the signed-carrier kernel and runtime for device builds. The host calls the low-level emulator ABI. A local library supplies the empty AOT range required by the device framework. macOS tests build the engine from source and embed the matching kernel. No Android system image is booted.
- Recovery mounts /system and /vendor read-only. System boot is a diagnostic serial log. Its guest storage persists, and first launch needs up to 9 GB free. Avoid putting private data in this development image. Only one boot per process is supported. Shut down the recovery shell with `poweroff -f` and relaunch.

## Reproduce

Use an arm64 Mac with macOS 27, Python 3.11+, CMake 3.27+, Ninja and Apple command-line tools. Allow 20 GB free. Run from the repo root. Preparation downloads pinned upstream artifacts, verifies SHA-256 and builds a local guest bundle. Binaries and caches are excluded from Git.

```sh
bash scripts/prepare.sh
bash scripts/mac-test.sh
```

Tests verify disk hashes, wrong-size rejection, repeat imports, five independent guest sessions with commands and clean shutdowns, and **reproduction of the current service failure**. Update the last assertion when the port advances. A green run does not mean that OpenHarmony finished booting.

For an iPhone Simulator with Xcode 27 and a booted iOS 26+ runtime, try the unverified source build below. The device frameworks cannot run in Simulator.

```sh
xcrun simctl list devices
UDID="YOUR_BOOTED_IPHONE_UUID" bash scripts/simulator.sh
```

For an ad hoc signed device archive targeting arm64 iOS 26+, use the following. A container must re-sign the executable and nested frameworks. No provisioning profile is supplied.

```sh
bash scripts/prepare.sh device
SDKROOT="$(xcrun --sdk iphoneos --show-sdk-path)" bash scripts/ios.sh
```

The local prototype was built with Apple Clang and the Theos iPhoneOS16.5.sdk at 4e758fde09452752d94494591eba65624e4aa56e. It used ZIP range extraction for the upstream frameworks. The preparation script downloads and verifies the entire release instead. The full clean build and simulator script still need validation on Xcode. The IPA passed macOS codesign verification and ZIP integrity checks. Neither test runs the app.

## License

Local source is GPL-2.0-or-later. Upstream code and images retain their own licenses. See [Kernarium licensing](https://github.com/imxieyi/Kernarium/tree/main/LICENSES) and [Oniro sources](https://github.com/eclipse-oniro4openharmony/manifest/tree/OpenHarmony-7.0-Release). This is an independent development build.

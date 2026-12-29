# iHarmony 0.1

[Download iHarmony 0.1](https://github.com/Abhi-Flex1/iHarmony/releases/tag/v0.1) for iPhone running iOS 26 or later. The IPA requires signing or a compatible container. The release page lists tested features and limitations.

iHarmony runs the ARM64 OpenHarmony 7.0 user space from Oniro 7.0.7 on a native User-Mode Linux kernel. It uses [Kernarium](https://github.com/imxieyi/Kernarium/tree/4c56c337e5f5ab658e9fe49706e817cba2ffb61d) and its Andarium graphics and execution components. The app always selects the gadgets engine. It requires no JIT entitlement or debugger.

## Using the guest

Choose System boot and tap Start OpenHarmony. Keep the app open during startup and allow 9 GB free. Swipe up to unlock. OpenHarmony draws the status bar and the three navigation keys. Change their order or return to gestures under Settings → System → System navigation. The device build connects the host battery through Kernarium's Virtio battery service. The network indicators still describe the emulated modem and WLAN. A two-finger tap opens the serial log. Tap Display to return. Relaunch iHarmony to change modes. Recovery mounts system and vendor read-only and accepts shell commands including `poweroff -f`.

- The iOS 26 launcher uses native UIKit and Liquid Glass. During startup, switch to Serial log for diagnostics. In the full-screen guest, swipe from the upper right for OpenHarmony controls. The app requests top and bottom edge gesture deferral. iOS determines whether a second swipe is required.
- The device requires Metal with Virtio-GPU, Virgl, Zink and KosmicKrisp. The guest runs at 720 × 1568 and 320 dpi. VKMS is used for simulator testing. The device requests a 60 or 120 Hz display mode based on the screen. Show frame rate reports fresh guest updates and completed Metal presentations separately on the device. The simulator reports UIKit submissions. The Mac probe counts fresh guest frames separately. Neither the iOS refresh cadence nor constant guest FPS is guaranteed.
- User-mode Ethernet provides outgoing networking and DNS for system boot. The Oniro App Store installed Oniro Browser in the Mac test guest. The app uses the host network connection. OpenHarmony's Wi-Fi and cellular icons do not mirror iOS radio state.
- Camera, microphone, location and motion sharing start off. Enable them before boot. Location and motion updates pause when the scene becomes inactive. The sensor bridge accepts GPS, accelerometer, gyroscope, magnetic field, pressure and proximity samples. Proximity monitoring may blank the phone screen when covered. Treat the guest as a single trust domain. Only enable access for trusted software.
- Brightness and built-in media volume changes come from OpenHarmony SettingsData. Volume uses the iOS system volume view and may be unavailable on some routes. The flashlight bridge listens for SceneBoard tile taps when camera access is enabled. Its tile can show the wrong state because the virtual camera service rejects flash commands. The app turns off a torch it activated when leaving the foreground.
- The vibrator listener maps timed effects to Core Haptics for up to two seconds and approximates patterns with impacts. Camera capture uses a single-plane V4L2 adapter for Kernarium. Camera preview, capture, microphone, system volume, torch, haptics and live sensors are experimental. A successful guest event or a video device node does not confirm physical hardware operation.
- The display uses the current iPhone window’s safe area to lower the status bar and raise OpenHarmony navigation. The guest still receives edge touches. Control Center tile colors are set by SceneBoard.
- The Precompiled libraries option enables a signed ahead-of-time translation built from 22 Oniro libraries. The CPU checks guest page contents before running a translation. The Mesa and ACE translations cover subsets of their executable segments to keep ARM64 branches in range. Uncovered instructions run on the interpreter. The switch lets you compare the same disk with the interpreter alone.
- Memory follows the runtime’s recommended budget for the selected CPU count, iOS process limit, physical RAM and available address space. A restricted process can have a 1.5 GiB ceiling. Select less RAM to leave room for the host. The GPU budget is recomputed at launch.
- Storage is shown in decimal GB tiers, following OpenHarmony’s rounding of system and data capacity. For example, 16 GB uses an 11 GiB data image plus the system partition and filesystem overhead. Storage grows at boot and cannot shrink. The slider accounts for blocks already allocated and reserves 5 GiB of host space. A sparse disk can run out of host space before reaching its nominal size. Back up your container before upgrading.
- Storage accounting uses the guest’s userdata block alias and Linux user quotas. On legacy disks an external quota file starts per-user accounting from the upgrade onward. The filesystem supplies the total and free space. Existing apps and files stay on the same disk.
- The HD vendor disk has its own filename so upgrading preserves user data. The app runs one guest per process. Keep private information out of this development image.

## Build

Use an Apple silicon Mac with Xcode 27, the Metal toolchain, Python 3.11+, CMake, Ninja, Meson, Mako, PyYAML, packaging, pkg-config, autoconf, automake, libtool, GLib, Homebrew e2fsprogs, LLVM, LLD, GNU sed, coreutils and GNU make. Select the full Xcode installation and put the Python build tools on PATH. Use a clean, case-sensitive directory for the kernel build.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
export IH_WORK=/Volumes/iHarmonyBuild
bash scripts/prepare.sh
bash kernel/prepare.sh
bash kernel/build.sh
bash scripts/mac-test.sh
bash scripts/ios.sh
```

Preparation verifies the pinned upstream archives, packages sparse guest images, and generates the AOT framework inputs. The first device build also compiles GPU and network dependencies. The build writes `build/iHarmony-0.1.ipa`. The ad hoc signed IPA needs re-signing with its nested frameworks before installation. No provisioning profile is supplied.

The host suite checks the display mailbox, disk hashes, wrong-size and repeat imports, five recovery sessions and system service startup. Run the iOS simulator separately with a booted iPhone simulator and its UDID.

```sh
export UDID=YOUR_BOOTED_IPHONE_UUID
bash scripts/simulator.sh
SIMCTL_CHILD_IH_BOOT=system xcrun simctl launch --terminate-running-process "$UDID" dev.abhiflex1.iharmony
bash scripts/ui-test.sh testUnlock
```

The UI test requires XcodeGen. It checks that the guest fills the screen, that UIKit supplies no navigation buttons, and sends the swipe. Inspect its screenshot attachments to confirm the launcher appeared.

## Guest integration

The vendor configuration mounts an updated capability list at early init. Only the Floatingnavigation entry changes. The build checks its distribution certificate against the pinned SystemUI signer before generating the list. The system partition and HAP stay unchanged. A one-shot guest service waits for SettingsData and inserts missing owner preferences in a single transaction. Existing choices take precedence.

## Metal profiling

Run `bash scripts/profile.sh` after preparation and kernel build on a Mac with Metal 4 and APFS. The probe boots a temporary copy of the guest using four CPUs, the offscreen Metal backend and the same AOT artifact as the device build. It unlocks, opens Settings, and sends four up/down drags. Check `.deps/settings.png` and `.deps/scroll.png` before using the numbers. The sequence assumes the default launcher layout and previously initialized data. A first boot can take longer. The probe reports new scanouts per elapsed second and the longest gap observed at the input sampling cadence. Sampling cannot establish exact presentation times on a phone.

Run `IH_CAM_TEST=ON bash scripts/profile.sh` for the synthetic camera probe. Inspect `.deps/camera.png` to check the Camera app. The [OpenHarmony Camera preview](evidence/guest-camera-01.png) shows the synthetic test chart received through the YUYV adapter. This test never uses the Mac’s physical camera.

## License

Local source is GPL-2.0-or-later. Upstream code and images retain their own licenses. See [Kernarium licensing](https://github.com/imxieyi/Kernarium/tree/main/LICENSES) and [Oniro sources](https://github.com/eclipse-oniro4openharmony/manifest/tree/OpenHarmony-7.0-Release). This is an independent development build.

# Cloud Mac handoff

Continue the whole iHarmony port in Abhi-Flex1/iHarmony. Use an Apple silicon cloud Mac with Xcode and Opus 5.6 as requested. Verify the selected model, macOS host, free space and iPhone Simulator runtime before starting. Use existing credits only. If that environment is unavailable, report the limitation.

Goal: boot genuine current stable OpenHarmony on iPhone with a working touch home screen and HAP apps. Use Andarium's native UML kernel, ARM64 gadgets and Metal presentation without JIT. No UTM SE, QEMU, streamed desktop or simulated launcher.

1. Read README.md and evidence/. Run scripts/prepare.sh and scripts/mac-test.sh. Keep the existing recovery path. Pin any changed upstream artifacts and record their digests.
2. Investigate the missing OpenHarmony access-token kernel interface and Binder caller identity propagation. The current Android UML kernel provides binderfs but service registration is denied. Port the necessary kernel interfaces and integrate with Kernarium’s kernel artifact and signed carrier workflow. Preserve permission checks. Determine HDF, display, input and remaining service requirements from guest logs.
3. Integrate Kernarium's presentation and touch APIs with the OpenHarmony display/input backends. The current app only presents a serial terminal. Preserve a diagnostic console and handle app suspension, memory pressure and clean restart.
4. Build a separate arm64 simulator app using scripts/simulator.sh as a starting point. Fix build and launch problems. Run repeat cold boots, exercise Settings, touch, text input, app launch, persistence, shutdown and memory pressure. Keep screenshots, logs and test outputs. Separate actual device results from simulator results.
5. Produce a re-signable arm64 IPA with no JIT requirement for zContainer. Verify embedded framework loading, signing and ZIP integrity. Report any untested install steps and unresolved issues. Push changes on a branch and open a PR on the private repository. Share build artifacts privately.

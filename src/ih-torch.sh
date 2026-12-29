#!/system/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# The emulator HAL rejects flash requests. Capture explicit SceneBoard taps
# only, rather than replaying unrelated app requests or boot state.
export PATH=/system/bin
# The HDI starts listening for UVC additions after the kernel enumerates
# built-in cameras. Replay discovery once the boot watcher signals readiness.
(
    for attempt in $(seq 1 120); do
        case "$(param get bootevent.boot.completed)" in true|1) break ;; esac
        sleep 1
    done
    sleep 2
    for node in /sys/class/video4linux/video10 /sys/class/video4linux/video12; do
        [ -r "$node/name" ] || continue
        case "$(cat "$node/name")" in virtio-camera*-capture) echo add >"$node/uevent" ;; esac
    done
) &
while :; do
    pid=$(pidof com.ohos.sceneboard)
    case "$pid" in ''|*[!0-9]*) sleep 1 ;; *) break ;; esac
done
hilog -P "$pid" -T CC | while IFS= read -r event; do
    case "$event" in
        *'Ctrl.FlashlightController: handleClick, status:'*'waiting:false, unavailable:false'*) echo 'IHCTRL T 1' >/dev/kmsg ;;
    esac
done

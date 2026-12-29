#!/system/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
export PATH=/system/bin
while :; do
    pid=$(pidof vibrator_host)
    case "$pid" in ''|*[!0-9]*) sleep 1 ;; *) break ;; esac
done
# This image's virtual vibrator only emits HDI events. Do not copy log text.
hilog -P "$pid" -T HDF_LOG_TAG | while IFS= read -r event; do
    case "$event" in
        *'Enter the StartOnce function,'*|*'StartByIntensity: duration is '*)
            duration=${event##*duration is }
            duration=${duration%%[!0-9]*}
            case "$duration" in ''|*[!0-9]*) duration=30 ;; esac
            echo "IHCTRL H $duration" >/dev/kmsg ;;
        *'Enter the Start function'*|*'Enter the PlayHapticPattern function'*) echo 'IHCTRL H 30' >/dev/kmsg ;;
        *'Enter the Stop function'*) echo 'IHCTRL H 0' >/dev/kmsg ;;
    esac
done

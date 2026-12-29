#!/system/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SettingsData creates the owner table on first boot. Only seed absent
# preferences so that changes made in System navigation survive a reboot.
export PATH=/system/bin
# Only expand a mounted data filesystem. Never run offline repair at boot.
if grep -q '^/dev/block/ubdd /data ext4 ' /proc/mounts; then
    mkdir -p /dev/block/by-name
    [ -e /dev/block/by-name/userdata ] || ln -s /dev/block/ubdd /dev/block/by-name/userdata
    resize2fs /dev/block/ubdd >/dev/kmsg 2>&1 || echo 'iHarmony resize failed' >/dev/kmsg
    /vendor/bin/ih-quota
fi
db=/data/app/el1/0/database/com.ohos.settingsdata/entry/rdb/settingsdata.db
for attempt in $(seq 1 120); do
    if [ -s "$db" ] && sqlite3 "$db" "
        BEGIN IMMEDIATE;
        INSERT INTO USER_SETTINGSDATA_100(KEYWORD,VALUE)
          SELECT 'floatingnavigation_exchange_button','1'
          WHERE NOT EXISTS (SELECT 1 FROM USER_SETTINGSDATA_100 WHERE KEYWORD='floatingnavigation_exchange_button');
        INSERT INTO USER_SETTINGSDATA_100(KEYWORD,VALUE)
          SELECT 'floatingNavigation','0'
          WHERE NOT EXISTS (SELECT 1 FROM USER_SETTINGSDATA_100 WHERE KEYWORD='floatingNavigation');
        COMMIT;"; then
        echo 'iHarmony navigation preferences ready' >/dev/kmsg
        exit 0
    fi
    sleep 1
done
exit 1

#!/system/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# Watch SettingsData writes, including its WAL. Never forward the database
# contents. Seed the baseline before accepting changes from the guest.
export PATH=/system/bin
db=/data/app/el1/0/database/com.ohos.settingsdata/entry/rdb/settingsdata.db
while [ ! -s "$db" ]; do sleep 2; done
query="SELECT CAST(VALUE AS INTEGER) FROM SETTINGSDATA WHERE KEYWORD='settings.display.screen_brightness_status';
SELECT CAST(VALUE AS INTEGER) FROM SETTINGSDATA WHERE KEYWORD='music_volume_builtin';"
sample() {
    values=$(sqlite3 -readonly "$db" "$query" 2>/dev/null) || return
    set -- $values
    [ "$#" = 2 ] || return
    if [ -n "$b" ] && [ "$b" != "$1" ]; then echo "IHCTRL B $1" >/dev/kmsg; fi
    if [ -n "$v" ] && [ "$v" != "$2" ]; then echo "IHCTRL V $2" >/dev/kmsg; fi
    b=$1
    v=$2
}
sample
inotifyd - "${db%/*}:c" | while read -r event dir name; do
    case "$name" in
        settingsdata.db|settingsdata.db-wal)
            sleep 0.08
            sample ;;
    esac
done

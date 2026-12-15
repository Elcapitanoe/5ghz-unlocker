#!/system/bin/sh
umask 077
export PATH="/system/bin:/system/xbin:/vendor/bin:/vendor/bin/hw:/data/adb/ksu/bin:$PATH"
case "$0" in
  */*) MODDIR=${0%/*} ;;
  *) MODDIR="." ;;
esac

if [ -x /system/bin/getprop ]; then GETPROP_BIN=/system/bin/getprop; else GETPROP_BIN=getprop; fi
if [ -x /system/bin/cmd ]; then CMD_BIN=/system/bin/cmd; else CMD_BIN=cmd; fi
if [ -x /system/bin/service ]; then SERVICE_BIN=/system/bin/service; else SERVICE_BIN=service; fi

BOOT_TIMEOUT_SEC=${WIFICTL_BOOT_TIMEOUT_SEC:-180}
WIFI_READY_TIMEOUT_SEC=${WIFICTL_WIFI_READY_TIMEOUT_SEC:-60}
POLL_SEC=${WIFICTL_BOOT_POLL_SEC:-2}

case "$BOOT_TIMEOUT_SEC" in ''|*[!0-9]*) BOOT_TIMEOUT_SEC=180 ;; esac
case "$WIFI_READY_TIMEOUT_SEC" in ''|*[!0-9]*) WIFI_READY_TIMEOUT_SEC=60 ;; esac
case "$POLL_SEC" in ''|*[!0-9.]*) POLL_SEC=2 ;; esac

now_epoch() {
  date +%s 2>/dev/null || printf '0'
}

deadline=$(( $(now_epoch) + BOOT_TIMEOUT_SEC ))
while [ "$("$GETPROP_BIN" sys.boot_completed 2>/dev/null)" != "1" ]; do
  if [ "$(now_epoch)" -ge "$deadline" ]; then
    sh "$MODDIR/wifictl.sh" record-error boot "boot_completed timeout after ${BOOT_TIMEOUT_SEC}s" >/dev/null 2>&1
    exit 1
  fi
  sleep "$POLL_SEC" 2>/dev/null || sleep 2
done

# Require stable Wi-Fi probes before touching WifiService during boot.
stable=0
deadline=$(( $(now_epoch) + WIFI_READY_TIMEOUT_SEC ))
while [ "$stable" -lt 3 ]; do
  if "$CMD_BIN" wifi status >/dev/null 2>&1; then
    stable=$((stable + 1))
  elif "$SERVICE_BIN" check wifi 2>/dev/null | grep -qi 'found'; then
    # Some ROMs restrict cmd wifi status; the core retries the actual operation.
    stable=$((stable + 1))
  else
    stable=0
  fi
  [ "$stable" -ge 3 ] && break
  if [ "$(now_epoch)" -ge "$deadline" ]; then
    sh "$MODDIR/wifictl.sh" record-error boot "Wi-Fi service not ready after ${WIFI_READY_TIMEOUT_SEC}s" >/dev/null 2>&1
    exit 1
  fi
  sleep "$POLL_SEC" 2>/dev/null || sleep 2
done

exec sh "$MODDIR/wifictl.sh" apply --source boot --no-save

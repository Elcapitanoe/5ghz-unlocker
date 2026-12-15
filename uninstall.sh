#!/system/bin/sh
umask 077
export PATH="/system/bin:/system/xbin:/vendor/bin:/vendor/bin/hw:/data/adb/ksu/bin:$PATH"
case "$0" in
  */*) MODDIR=${0%/*} ;;
  *) MODDIR="." ;;
esac

# Clear only the runtime override; overlay removal still requires reboot.
if [ -f "$MODDIR/wifictl.sh" ]; then
  sh "$MODDIR/wifictl.sh" reset --source uninstall --no-save >/dev/null 2>&1
  exit $?
fi

if [ -x /system/bin/cmd ]; then CMD_BIN=/system/bin/cmd; else CMD_BIN=cmd; fi
"$CMD_BIN" wifi force-country-code disabled >/dev/null 2>&1
exit $?

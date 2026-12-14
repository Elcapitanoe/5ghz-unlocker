#!/system/bin/sh
export PATH="/system/bin:/system/xbin:/vendor/bin:/vendor/bin/hw:/data/adb/ksu/bin:$PATH"
case "$0" in
  */*) MODDIR=${0%/*} ;;
  *) MODDIR="." ;;
esac

read_reg_domain() {
  REG=$(iw reg get 2>/dev/null | awk '
    /phy#0/ { f=1 }
    f && /country/ { sub(/:/, "", $2); print $2; exit }
    /country/ && !g { sub(/:/, "", $2); g=$2 }
    END { if (!f && g) print g }
  ')
  if [ -z "$REG" ] || [ "$REG" = "00" ]; then
    REG=$(cmd wifi get-country-code 2>/dev/null | awk '{ for (i=1; i<=NF; i++) if ($i ~ /^[A-Z][A-Z]$/) { print $i; exit } }')
  fi
  printf '%s' "$REG"
}

while [ "$(getprop sys.boot_completed)" != "1" ]; do
  sleep 2
done

i=0
while ! cmd wifi status >/dev/null 2>&1; do
  [ "$i" -ge 20 ] && break
  sleep 2
  i=$((i + 1))
done
sleep 2

CC="US"
if [ -f "$MODDIR/country.conf" ]; then
  RAW_CC=$(tr -cd 'A-Za-z' < "$MODDIR/country.conf" | tr 'a-z' 'A-Z')
  [ -n "$RAW_CC" ] && CC="$RAW_CC"
fi

if [ "$CC" = "ID" ] || [ "$CC" = "DISABLED" ]; then
  cmd wifi force-country-code disabled >/dev/null 2>&1
  exit 0
fi

cmd wifi force-country-code enabled "$CC" >/dev/null 2>&1
sleep 1

CUR=$(read_reg_domain)
if [ "$CUR" != "$CC" ]; then
  sleep 2
  CUR=$(read_reg_domain)
fi

if [ "$CUR" != "$CC" ] && cmd wifi status 2>/dev/null | grep -qi "wifi is enabled"; then
  cmd wifi set-wifi-enabled disabled >/dev/null 2>&1 || svc wifi disable >/dev/null 2>&1
  sleep 2
  cmd wifi force-country-code enabled "$CC" >/dev/null 2>&1
  cmd wifi set-wifi-enabled enabled >/dev/null 2>&1 || svc wifi enable >/dev/null 2>&1
  sleep 3
  cmd wifi force-country-code enabled "$CC" >/dev/null 2>&1
fi

wpa_cli -i wlan0 driver COUNTRY "$CC" >/dev/null 2>&1

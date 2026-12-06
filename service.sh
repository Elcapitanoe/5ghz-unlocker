#!/system/bin/sh
MODDIR=${0%/*}

while [ "$(getprop sys.boot_completed)" != "1" ]; do
  sleep 2
done

i=0
while ! cmd wifi status >/dev/null 2>&1; do
  sleep 2
  i=$((i + 1))
  [ "$i" -ge 20 ] && break
done
sleep 2

CC="US"
[ -f "$MODDIR/country.conf" ] && CC=$(tr -cd 'A-Za-z' < "$MODDIR/country.conf" | tr 'a-z' 'A-Z')

if [ "$CC" = "ID" ] || [ "$CC" = "DISABLED" ]; then
  cmd wifi force-country-code disabled >/dev/null 2>&1
  exit 0
fi

[ -z "$CC" ] && CC="US"
cmd wifi force-country-code enabled "$CC" >/dev/null 2>&1
sleep 1

CUR=$(iw reg get 2>/dev/null | awk '/phy#0/{f=1} f && /country/{sub(/:/, "", $2); print $2; exit}')
if [ "$CUR" != "$CC" ]; then
  if cmd wifi status 2>/dev/null | grep -qi "wifi is enabled"; then
    svc wifi disable >/dev/null 2>&1
    sleep 2
    cmd wifi force-country-code enabled "$CC" >/dev/null 2>&1
    svc wifi enable >/dev/null 2>&1
    sleep 3
  fi
fi

wpa_cli -i wlan0 driver COUNTRY "$CC" >/dev/null 2>&1

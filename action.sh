#!/system/bin/sh
MODDIR=${0%/*}

echo "=== 5GHz Unlocker ==="
echo "- Saving target country code: US"
printf 'US\n' > "$MODDIR/country.conf"

echo "- Disabling Wi-Fi..."
svc wifi disable >/dev/null 2>&1
sleep 2

echo "- Applying country code (US)..."
cmd wifi force-country-code enabled US >/dev/null 2>&1

echo "- Enabling Wi-Fi..."
svc wifi enable >/dev/null 2>&1

echo "- Waiting for Wi-Fi connection..."
i=0
LINK=""
while [ "$i" -lt 10 ]; do
  sleep 1
  OUT=$(iw dev wlan0 link 2>/dev/null)
  case "$OUT" in
    *"SSID:"*)
      LINK="$OUT"
      break
      ;;
  esac
  i=$((i + 1))
done

REG=$(iw reg get 2>/dev/null | awk '/phy#0/{f=1} f && /country/{sub(/:/, "", $2); print $2; exit}')
echo "- Active Reg Domain (phy#0): ${REG:-unknown}"

if [ -n "$LINK" ]; then
  SSID=$(printf '%s\n' "$LINK" | awk -F'SSID: ' '/SSID:/{print $2; exit}')
  FREQ=$(printf '%s\n' "$LINK" | awk '/freq:/{print $2; exit}')
  RATE=$(printf '%s\n' "$LINK" | awk -F'rx bitrate: ' '/rx bitrate:/{print $2; exit}')
  echo "- Connected to: $SSID ($FREQ MHz)"
  echo "- RX Link Speed: $RATE"
else
  echo "- Wi-Fi is still reconnecting. Check your network details shortly."
fi

echo "=== Done ==="

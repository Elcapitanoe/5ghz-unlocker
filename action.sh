#!/system/bin/sh
MODDIR=${0%/*}

echo "=== 5GHz Unlocker ==="
echo "- Saving target country code: US"
printf 'US\n' > "$MODDIR/country.conf"

echo "- Restarting Wi-Fi with US reg domain..."
svc wifi disable >/dev/null 2>&1
sleep 2
cmd wifi force-country-code enabled US >/dev/null 2>&1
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

REG=$(iw reg get 2>/dev/null | awk '
  /phy#0/ { f=1 }
  f && /country/ { sub(/:/, "", $2); print $2; exit }
  /country/ && !g { sub(/:/, "", $2); g=$2 }
  END { if (!f && g) print g }
')
echo "- Active Reg Domain (phy#0): ${REG:-unknown}"

if [ -n "$LINK" ]; then
  printf '%s\n' "$LINK" | awk -F': ' '
    /SSID:/ { ssid=$2 }
    /freq:/ { freq=$2 }
    /rx bitrate:/ { rate=$2 }
    END {
      if (ssid != "") printf "- Connected to: %s (%s MHz)\n", ssid, freq
      if (rate != "") printf "- RX Link Speed: %s\n", rate
    }
  '
else
  echo "- Wi-Fi is still reconnecting. Check your network details shortly."
fi

echo "=== Done ==="

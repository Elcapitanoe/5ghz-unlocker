#!/system/bin/sh
export PATH="/system/bin:/system/xbin:/vendor/bin:/vendor/bin/hw:/data/adb/ksu/bin:$PATH"
case "$0" in
  */*) MODDIR=${0%/*} ;;
  *) MODDIR="." ;;
esac

wifi_disable() {
  cmd wifi set-wifi-enabled disabled >/dev/null 2>&1 || svc wifi disable >/dev/null 2>&1
}

wifi_enable() {
  cmd wifi set-wifi-enabled enabled >/dev/null 2>&1 || svc wifi enable >/dev/null 2>&1
}

get_reg_domain() {
  REG=$(iw reg get 2>/dev/null | awk '
    /phy#0/ { f=1 }
    f && /country/ { sub(/:/, "", $2); print $2; exit }
    /country/ && !g { sub(/:/, "", $2); g=$2 }
    END { if (!f && g) print g }
  ')
  if [ -z "$REG" ] || [ "$REG" = "00" ]; then
    CMD_REG=$(cmd wifi get-country-code 2>/dev/null | awk '{ for (i=1; i<=NF; i++) if ($i ~ /^[A-Z][A-Z]$/) { print $i; exit } }')
    [ -n "$CMD_REG" ] && REG="$CMD_REG"
  fi
  if [ -z "$REG" ] || [ "$REG" = "00" ]; then
    WPA_REG=$(wpa_cli -i wlan0 get country 2>/dev/null | tr -cd 'A-Za-z' | tr 'a-z' 'A-Z')
    [ -n "$WPA_REG" ] && REG="$WPA_REG"
  fi
  printf '%s' "$REG"
}

echo "=== 5GHz Unlocker ==="
echo "- Saving target country code: US"
printf 'US\n' > "$MODDIR/country.conf" || echo "! Failed to write $MODDIR/country.conf"

echo "- Restarting Wi-Fi with US reg domain..."
if ! wifi_disable; then
  echo "! Failed to disable Wi-Fi (cmd/svc unavailable)"
fi
sleep 2

if ! cmd wifi force-country-code enabled US >/dev/null 2>&1; then
  echo "! cmd wifi force-country-code failed"
fi

if ! wifi_enable; then
  echo "! Failed to enable Wi-Fi (cmd/svc unavailable)"
fi
sleep 2

cmd wifi force-country-code enabled US >/dev/null 2>&1
wpa_cli -i wlan0 driver COUNTRY US >/dev/null 2>&1

echo "- Waiting for Wi-Fi connection..."
i=0
SSID=""
FREQ=""
RX=""
TX=""
while [ "$i" -lt 12 ]; do
  sleep 1
  IW_OUT=$(iw dev wlan0 link 2>/dev/null)
  case "$IW_OUT" in
    *"SSID:"*)
      SSID=$(printf '%s\n' "$IW_OUT" | awk -F': ' '/SSID:/ { print $2; exit }')
      FREQ=$(printf '%s\n' "$IW_OUT" | awk -F': ' '/freq:/ { print $2; exit }')
      RX=$(printf '%s\n' "$IW_OUT" | awk -F': ' '/rx bitrate:/ { print $2; exit }')
      TX=$(printf '%s\n' "$IW_OUT" | awk -F': ' '/tx bitrate:/ { print $2; exit }')
      break
      ;;
  esac

  CMD_OUT=$(cmd wifi status 2>/dev/null)
  case "$CMD_OUT" in
    *"Wifi is connected to"*|*"SSID: \""*)
      SSID=$(printf '%s\n' "$CMD_OUT" | sed -n 's/.*SSID: "\([^"]*\)".*/\1/p' | head -n1)
      [ -z "$SSID" ] && SSID=$(printf '%s\n' "$CMD_OUT" | sed -n 's/.*Wifi is connected to "\([^"]*\)".*/\1/p' | head -n1)
      FREQ=$(printf '%s\n' "$CMD_OUT" | sed -n 's/.*Frequency: \([0-9]*\)MHz.*/\1/p' | head -n1)
      RX=$(printf '%s\n' "$CMD_OUT" | sed -n 's/.*Rx Link speed: \([0-9]*\)Mbps.*/\1 Mbps/p' | head -n1)
      [ -z "$RX" ] && RX=$(printf '%s\n' "$CMD_OUT" | sed -n 's/.*Link speed: \([0-9]*\)Mbps.*/\1 Mbps/p' | head -n1)
      TX=$(printf '%s\n' "$CMD_OUT" | sed -n 's/.*Tx Link speed: \([0-9]*\)Mbps.*/\1 Mbps/p' | head -n1)
      [ -z "$TX" ] && TX=$(printf '%s\n' "$CMD_OUT" | sed -n 's/.*Link speed: \([0-9]*\)Mbps.*/\1 Mbps/p' | head -n1)
      [ -n "$SSID" ] && break
      ;;
  esac

  WPA_OUT=$(wpa_cli -i wlan0 status 2>/dev/null)
  case "$WPA_OUT" in
    *"wpa_state=COMPLETED"*)
      SSID=$(printf '%s\n' "$WPA_OUT" | awk -F'=' '/^ssid=/ { print $2; exit }')
      FREQ=$(printf '%s\n' "$WPA_OUT" | awk -F'=' '/^freq=/ { print $2; exit }')
      SIG_OUT=$(wpa_cli -i wlan0 signal_poll 2>/dev/null)
      SPD=$(printf '%s\n' "$SIG_OUT" | awk -F'=' '/^LINKSPEED=/ { print $2; exit }')
      [ -n "$SPD" ] && RX="${SPD} Mbps" && TX="${SPD} Mbps"
      [ -n "$SSID" ] && break
      ;;
  esac

  i=$((i + 1))
done

REG=$(get_reg_domain)
echo "- Active Reg Domain: ${REG:-unknown}"

if [ -n "$SSID" ]; then
  echo "- Connected to: $SSID${FREQ:+ (${FREQ} MHz)}"
  [ -n "$RX" ] && echo "- RX: $RX"
  [ -n "$TX" ] && echo "- TX: $TX"
else
  echo "- Wi-Fi is still reconnecting. Check your network details shortly."
fi

echo "=== Done ==="

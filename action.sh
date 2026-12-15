#!/system/bin/sh
set -f
umask 077
export PATH="/system/bin:/system/xbin:/vendor/bin:/vendor/bin/hw:/data/adb/ksu/bin:$PATH"
case "$0" in
  */*) MODDIR=${0%/*} ;;
  *) MODDIR="." ;;
esac

echo "=== 5GHz Unlocker ==="

# No argument applies the saved region; an explicit code is saved after verification.
if [ "$#" -gt 0 ]; then
  OUTPUT=$(sh "$MODDIR/wifictl.sh" apply "$1" --source action --save 2>&1)
else
  OUTPUT=$(sh "$MODDIR/wifictl.sh" apply --source action --no-save 2>&1)
fi
RC=$?

RESULT=""
TARGET=""
SAVED=""
REG=""
CONNECTED="0"
SSID=""
FREQ=""
WIDTH=""
RX=""
TX=""
MESSAGE=""

OLD_IFS=$IFS
IFS='
'
for line in $OUTPUT; do
  key=${line%%=*}
  value=${line#*=}
  case "$key" in
    result) RESULT="$value" ;;
    target) TARGET="$value" ;;
    saved) SAVED="$value" ;;
    reg) REG="$value" ;;
    connected) CONNECTED="$value" ;;
    ssid) SSID="$value" ;;
    freq_mhz) FREQ="$value" ;;
    width_mhz) WIDTH="$value" ;;
    rx) RX="$value" ;;
    tx) TX="$value" ;;
    message) MESSAGE="$value" ;;
  esac
done
IFS=$OLD_IFS

if [ -z "$RESULT" ]; then
  printf '%s\n' "$OUTPUT"
  echo "! Wi-Fi control core did not return a valid result"
  echo "=== Failed ==="
  exit 4
fi

echo "- Target region: ${TARGET:-unknown}"
echo "- Saved region: ${SAVED:-unknown}"
echo "- Active reg domain: ${REG:-unknown}"
if [ "$CONNECTED" = "1" ]; then
  echo "- Connected to: ${SSID:-unknown}${FREQ:+ (${FREQ} MHz)}${WIDTH:+, ${WIDTH} MHz width}"
  [ -n "$RX" ] && echo "- RX: $RX"
  [ -n "$TX" ] && echo "- TX: $TX"
else
  echo "- Wi-Fi is not connected"
fi
[ -n "$MESSAGE" ] && echo "- $MESSAGE"

if [ "$RC" -eq 0 ]; then
  echo "=== Done ==="
else
  echo "=== Failed ==="
fi
exit "$RC"

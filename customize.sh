#!/system/bin/sh
# shellcheck disable=SC2034
SKIPUNZIP=0
umask 077

# Fallbacks keep installer logic testable outside a root manager.
if ! command -v ui_print >/dev/null 2>&1; then
  ui_print() { echo "$1"; }
fi
if ! command -v abort >/dev/null 2>&1; then
  abort() {
    ui_print "$1"
    exit 1
  }
fi
if ! command -v set_perm >/dev/null 2>&1; then
  set_perm() {
    chown "$2:$3" "$1" 2>/dev/null || true
    chmod "$4" "$1" 2>/dev/null || true
  }
fi
if ! command -v set_perm_recursive >/dev/null 2>&1; then
  set_perm_recursive() {
    chown -R "$2:$3" "$1" 2>/dev/null || true
    find "$1" -type d -exec chmod "$4" {} + 2>/dev/null || true
    find "$1" -type f -exec chmod "$5" {} + 2>/dev/null || true
  }
fi
if ! command -v grep_prop >/dev/null 2>&1; then
  grep_prop() {
    sed -n "s/^$1=//p" "$2" 2>/dev/null | head -n 1
  }
fi

[ -n "$MODPATH" ] || abort "! MODPATH is not set"

# No device guard: identity evidence cannot guarantee support across custom ROMs.
# Installation proceeds only when the stock INI exists and patches cleanly.
ui_print "! No device guard: intended for Redmi Note 10 Pro/Pro Max (sweet/sweetin) only."
ui_print "! No guarantee for every custom ROM or device; install at your own risk."

find_stock_ini() {
  # Prefer the test override, then Magisk mirrors, then the live vendor path.
  for candidate in \
    "$WCNSS_STOCK_INI" \
    /sbin/.magisk/mirror/vendor/etc/wifi/WCNSS_qcom_cfg.ini \
    /data/adb/magisk/mirror/vendor/etc/wifi/WCNSS_qcom_cfg.ini \
    /mnt/vendor/etc/wifi/WCNSS_qcom_cfg.ini \
    /vendor/etc/wifi/WCNSS_qcom_cfg.ini
  do
    if [ -n "$candidate" ] && [ -f "$candidate" ]; then
      printf '%s' "$candidate"
      return 0
    fi
  done
  return 1
}

STOCK_INI=$(find_stock_ini)
[ -n "$STOCK_INI" ] || abort "! Stock WCNSS_qcom_cfg.ini not found; installation aborted."

MOD_ID=$(grep_prop id "$MODPATH/module.prop" 2>/dev/null)
[ -z "$MOD_ID" ] && MOD_ID="sweet_5ghz_unlock"

# Patch only the approved keys; preserve every other stock value.
TARGET_DIR="$MODPATH/system/vendor/etc/wifi"
TARGET_INI="$TARGET_DIR/WCNSS_qcom_cfg.ini"
TMP_INI="$MODPATH/.WCNSS_qcom_cfg.ini.tmp.$$"
rm -f "$TMP_INI"

if ! awk '
  BEGIN {
    approved["g11dSupportEnabled"] = "0"
    approved["gEnableBypass11d"] = "1"
  }
  /^[[:space:]]*END[[:space:]]*$/ {
    for (key in approved) {
      if (!seen[key]) {
        print key "=" approved[key]
        seen[key] = 1
      }
    }
    print "END"
    saw_end = 1
    next
  }
  {
    line = $0
    key = line
    sub(/^[[:space:]]*/, "", key)
    sub(/[[:space:]]*=.*/, "", key)
    if (key in approved) {
      if (!seen[key]) {
        print key "=" approved[key]
        seen[key] = 1
      }
      next
    }
    print line
  }
  END {
    if (!saw_end) {
      for (key in approved) {
        if (!seen[key]) print key "=" approved[key]
      }
      print "END"
    }
  }
' "$STOCK_INI" > "$TMP_INI"; then
  rm -f "$TMP_INI"
  abort "! Failed to patch stock WCNSS_qcom_cfg.ini; installation aborted."
fi

count_exact() {
  grep -Ec "^$1=$2$" "$TMP_INI" 2>/dev/null || printf '0'
}

if [ ! -s "$TMP_INI" ] || \
   [ "$(count_exact g11dSupportEnabled 0)" != "1" ] || \
   [ "$(count_exact gEnableBypass11d 1)" != "1" ] || \
   ! grep -Eq '^[[:space:]]*END[[:space:]]*$' "$TMP_INI"; then
  rm -f "$TMP_INI"
  abort "! Generated WCNSS_qcom_cfg.ini failed validation; installation aborted."
fi

mkdir -p "$TARGET_DIR" || {
  rm -f "$TMP_INI"
  abort "! Failed to create module vendor Wi-Fi directory."
}
mv -f "$TMP_INI" "$TARGET_INI" || {
  rm -f "$TMP_INI"
  abort "! Failed to install generated WCNSS_qcom_cfg.ini."
}
ui_print "- Generated Wi-Fi config from stock file with approved regulatory patches"

EXISTING_CONF="/data/adb/modules/$MOD_ID/country.conf"
if [ -f "$EXISTING_CONF" ]; then
  SAVED_CC=$(tr -cd 'A-Za-z' < "$EXISTING_CONF" | tr 'a-z' 'A-Z')
  case "$SAVED_CC" in
    US|SG|JP|GB|ID|DISABLED)
      ui_print "- Preserving existing country.conf ($SAVED_CC)"
      printf '%s\n' "$SAVED_CC" > "$MODPATH/country.conf"
      ;;
    *)
      ui_print "- Existing country.conf was invalid; resetting saved region to US"
      printf 'US\n' > "$MODPATH/country.conf"
      ;;
  esac
fi
[ -f "$MODPATH/country.conf" ] || printf 'US\n' > "$MODPATH/country.conf"

EXISTING_LOG="/data/adb/modules/$MOD_ID/exec.log"
if [ -f "$EXISTING_LOG" ]; then
  ui_print "- Preserving existing exec.log"
  cp -f "$EXISTING_LOG" "$MODPATH/exec.log"
fi
rm -f "$MODPATH/.runtime-state"

if [ -z "$KSU" ] && [ -z "$APATCH" ]; then
  set_perm_recursive "$MODPATH" 0 0 0755 0644
else
  set_perm_recursive "$MODPATH/system" 0 0 0755 0644
fi

set_perm "$TARGET_INI" 0 0 0644
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755
set_perm "$MODPATH/wifictl.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
set_perm "$MODPATH/country.conf" 0 0 0600
if [ -f "$MODPATH/exec.log" ]; then
  set_perm "$MODPATH/exec.log" 0 0 0600
fi

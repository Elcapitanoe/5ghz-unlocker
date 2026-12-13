#!/system/bin/sh
SKIPUNZIP=0

MOD_ID=$(grep_prop id "$MODPATH/module.prop" 2>/dev/null)
[ -z "$MOD_ID" ] && MOD_ID="sweet_5ghz_unlock"

EXISTING_CONF="/data/adb/modules/$MOD_ID/country.conf"
if [ -f "$EXISTING_CONF" ]; then
  SAVED_CC=$(tr -cd 'A-Za-z' < "$EXISTING_CONF" | tr 'a-z' 'A-Z')
  case "$SAVED_CC" in
    US|SG|JP|GB|ID|DISABLED)
      ui_print "- Preserving existing country.conf ($SAVED_CC)"
      printf '%s\n' "$SAVED_CC" > "$MODPATH/country.conf"
      ;;
  esac
fi

EXISTING_LOG="/data/adb/modules/$MOD_ID/exec.log"
if [ -f "$EXISTING_LOG" ]; then
  ui_print "- Preserving existing exec.log"
  cp -f "$EXISTING_LOG" "$MODPATH/exec.log"
fi

if [ -z "$KSU" ] && [ -z "$APATCH" ]; then
  set_perm_recursive "$MODPATH" 0 0 0755 0644
else
  set_perm_recursive "$MODPATH/system" 0 0 0755 0644
  set_perm "$MODPATH/country.conf" 0 0 0644
fi

set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755
[ -f "$MODPATH/exec.log" ] && set_perm "$MODPATH/exec.log" 0 0 0644

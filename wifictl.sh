#!/system/bin/sh
# Shared Wi-Fi control core. Run with no arguments for usage.

umask 077
export PATH="/system/bin:/system/xbin:/vendor/bin:/vendor/bin/hw:/data/adb/ksu/bin:$PATH"

case "$0" in
  */*) SCRIPT_DIR=${0%/*} ;;
  *) SCRIPT_DIR="." ;;
esac
MODDIR=${WIFICTL_MODDIR:-$SCRIPT_DIR}
CONFFILE="$MODDIR/country.conf"
LOGFILE="$MODDIR/exec.log"
LOCKDIR="$MODDIR/.wifictl.lock"
RUNTIME_STATE="$MODDIR/.runtime-state"

# Prefer Android binaries by absolute path; bare `svc` may resolve to BusyBox runsv.
if [ -x /system/bin/cmd ]; then CMD_BIN=/system/bin/cmd; else CMD_BIN=cmd; fi
if [ -x /system/bin/settings ]; then SETTINGS_BIN=/system/bin/settings; else SETTINGS_BIN=settings; fi
if [ -x /system/bin/svc ]; then SVC_BIN=/system/bin/svc; else SVC_BIN=""; fi

LOCK_WAIT_SEC=${WIFICTL_LOCK_WAIT_SEC:-20}
LOCK_STALE_SEC=${WIFICTL_LOCK_STALE_SEC:-120}
REG_TIMEOUT_SEC=${WIFICTL_REG_TIMEOUT_SEC:-10}
RECONNECT_TIMEOUT_SEC=${WIFICTL_RECONNECT_TIMEOUT_SEC:-12}
STATE_TIMEOUT_SEC=${WIFICTL_STATE_TIMEOUT_SEC:-5}
BOOT_APPLY_TIMEOUT_SEC=${WIFICTL_BOOT_APPLY_TIMEOUT_SEC:-90}
BOOT_RETRY_SEC=${WIFICTL_BOOT_RETRY_SEC:-5}
POLL_SEC=${WIFICTL_POLL_SEC:-1}

TRACE=""
LOCK_HELD=0
SAVED_CC="US"
CONFIG_ERROR=0
ST_REG=""
ST_WIFI_ENABLED="unknown"
ST_CONNECTED=0
ST_SSID=""
ST_FREQ=""
ST_WIDTH=""
ST_RX=""
ST_TX=""
ST_SIGNAL=""

is_uint() {
  case "$1" in
    ''|*[!0-9]*) return 1 ;;
    *) return 0 ;;
  esac
}

is_number() {
  case "$1" in
    ''|*[!0-9.]*|*.*.*) return 1 ;;
    *) return 0 ;;
  esac
}

is_uint "$LOCK_WAIT_SEC" || LOCK_WAIT_SEC=20
is_uint "$LOCK_STALE_SEC" || LOCK_STALE_SEC=120
is_uint "$REG_TIMEOUT_SEC" || REG_TIMEOUT_SEC=10
is_uint "$RECONNECT_TIMEOUT_SEC" || RECONNECT_TIMEOUT_SEC=12
is_uint "$STATE_TIMEOUT_SEC" || STATE_TIMEOUT_SEC=5
is_uint "$BOOT_APPLY_TIMEOUT_SEC" || BOOT_APPLY_TIMEOUT_SEC=90
is_number "$BOOT_RETRY_SEC" || BOOT_RETRY_SEC=5
is_number "$POLL_SEC" || POLL_SEC=1

now_epoch() {
  date +%s 2>/dev/null || printf '0'
}

one_line() {
  printf '%s' "$1" | tr '\r\n|' '   ' | sed 's/[[:space:]][[:space:]]*/ /g; s/^ //; s/ $//'
}

trace_add() {
  _line=$(one_line "$1" | cut -c1-300)
  [ -n "$_line" ] || return 0
  if [ -n "$TRACE" ]; then
    TRACE="$TRACE\\n$_line"
  else
    TRACE="$_line"
  fi
}

normalize_cc() {
  printf '%s' "$1" | tr -cd 'A-Za-z' | tr 'a-z' 'A-Z'
}

valid_cc() {
  case "$1" in
    US|SG|JP|GB|ID|DISABLED) return 0 ;;
    *) return 1 ;;
  esac
}

valid_source() {
  case "$1" in
    boot|action|webui|uninstall|cli) return 0 ;;
    *) return 1 ;;
  esac
}

source_label() {
  case "$1" in
    boot) printf 'BOOT' ;;
    action) printf 'CLI' ;;
    webui) printf 'WEBUI' ;;
    uninstall) printf 'UNINSTALL' ;;
    *) printf 'CLI' ;;
  esac
}

read_saved() {
  SAVED_CC="US"
  CONFIG_ERROR=0
  [ -f "$CONFFILE" ] || return 0
  _raw=$(cat "$CONFFILE" 2>/dev/null)
  _cc=$(normalize_cc "$_raw")
  if valid_cc "$_cc"; then
    SAVED_CC="$_cc"
  else
    CONFIG_ERROR=1
    SAVED_CC="US"
  fi
}

write_saved() {
  _cc="$1"
  valid_cc "$_cc" || return 1
  _tmp="$CONFFILE.tmp.$$"
  rm -f "$_tmp"
  printf '%s\n' "$_cc" > "$_tmp" || return 1
  chmod 0600 "$_tmp" 2>/dev/null || true
  mv -f "$_tmp" "$CONFFILE" || { rm -f "$_tmp"; return 1; }
  chmod 0600 "$CONFFILE" 2>/dev/null || true
  SAVED_CC="$_cc"
  CONFIG_ERROR=0
  return 0
}

boot_id() {
  cat /proc/sys/kernel/random/boot_id 2>/dev/null || printf 'unknown'
}

write_runtime_state() {
  _tmp="$RUNTIME_STATE.tmp.$$"
  printf '%s %s %s\n' "$(boot_id)" "$1" "$(now_epoch)" > "$_tmp" 2>/dev/null || return 1
  chmod 0600 "$_tmp" 2>/dev/null || true
  mv -f "$_tmp" "$RUNTIME_STATE" 2>/dev/null || { rm -f "$_tmp"; return 1; }
}

runtime_state_is() {
  _want="$1"
  [ -f "$RUNTIME_STATE" ] || return 1
  _saved_boot=$(awk '{print $1; exit}' "$RUNTIME_STATE" 2>/dev/null)
  _saved_target=$(awk '{print $2; exit}' "$RUNTIME_STATE" 2>/dev/null)
  [ "$_saved_boot" = "$(boot_id)" ] && [ "$_saved_target" = "$_want" ]
}

rotate_log_locked() {
  [ -f "$LOGFILE" ] || return 0
  _lines=$(wc -l < "$LOGFILE" 2>/dev/null | tr -cd '0-9')
  _bytes=$(wc -c < "$LOGFILE" 2>/dev/null | tr -cd '0-9')
  [ -n "$_lines" ] || _lines=0
  [ -n "$_bytes" ] || _bytes=0
  if [ "$_lines" -gt 200 ] || [ "$_bytes" -gt 65536 ]; then
    _tmp="$LOGFILE.tmp.$$"
    tail -n 200 "$LOGFILE" > "$_tmp" 2>/dev/null || { rm -f "$_tmp"; return 1; }
    chmod 0600 "$_tmp" 2>/dev/null || true
    mv -f "$_tmp" "$LOGFILE" || { rm -f "$_tmp"; return 1; }
  fi
  chmod 0600 "$LOGFILE" 2>/dev/null || true
}

log_event_locked() {
  _source=$(source_label "$1")
  _label=$(one_line "$2")
  _status=$(one_line "$3")
  _detail=$(one_line "$4")
  _ts=$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null)
  [ -n "$_ts" ] || _ts="unknown-time"
  printf '%s | %s | %s | %s | %s | %s\n' \
    "$_ts" "$_source" "$_label" "$_status" "$_detail" "$TRACE" >> "$LOGFILE" 2>/dev/null || return 1
  chmod 0600 "$LOGFILE" 2>/dev/null || true
  rotate_log_locked
}

release_lock() {
  [ "$LOCK_HELD" -eq 1 ] || return 0
  _owner_pid=""
  [ -f "$LOCKDIR/owner" ] && _owner_pid=$(awk '{print $1; exit}' "$LOCKDIR/owner" 2>/dev/null)
  if [ "$_owner_pid" = "$$" ]; then
    rm -f "$LOCKDIR/owner" 2>/dev/null
    rmdir "$LOCKDIR" 2>/dev/null || rm -rf "$LOCKDIR"
  fi
  LOCK_HELD=0
}

acquire_lock() {
  _source="$1"
  _operation="$2"
  _deadline=$(( $(now_epoch) + LOCK_WAIT_SEC ))
  while ! mkdir "$LOCKDIR" 2>/dev/null; do
    _now=$(now_epoch)
    _owner_epoch=""
    [ -f "$LOCKDIR/owner" ] && _owner_epoch=$(awk '{print $2; exit}' "$LOCKDIR/owner" 2>/dev/null)
    if is_uint "$_owner_epoch" && [ $(( _now - _owner_epoch )) -gt "$LOCK_STALE_SEC" ]; then
      _stale="$LOCKDIR.stale.$$"
      if mv "$LOCKDIR" "$_stale" 2>/dev/null; then
        rm -rf "$_stale"
        continue
      fi
    fi
    if [ "$_now" -ge "$_deadline" ]; then
      return 3
    fi
    sleep "$POLL_SEC" 2>/dev/null || sleep 1
  done
  printf '%s %s %s %s\n' "$$" "$(now_epoch)" "$_source" "$_operation" > "$LOCKDIR/owner" 2>/dev/null || true
  chmod 0600 "$LOCKDIR/owner" 2>/dev/null || true
  LOCK_HELD=1
  trap 'release_lock' EXIT INT TERM
  return 0
}

lock_active() {
  [ -d "$LOCKDIR" ] && printf '1' || printf '0'
}

parse_reg_iw() {
  awk '
    /^phy#0([[:space:]]|$)/ { in_phy=1; next }
    /^phy#/ { if (in_phy) exit }
    in_phy && /country[[:space:]]+[A-Z0-9][A-Z0-9]:/ {
      code=$2
      sub(/:.*/, "", code)
      if (code != "00") print code
      exit
    }
  '
}

parse_reg_cmd() {
  awk '
    {
      line=$0
      lower=tolower(line)
      if (lower ~ /country code/) {
        for (i=1; i<=NF; i++) {
          token=$i
          gsub(/[^A-Za-z]/, "", token)
          token=toupper(token)
          if (token ~ /^[A-Z][A-Z]$/ && token != "OK" && token != "NA") {
            print token
            exit
          }
        }
      }
      if ($0 ~ /^[[:space:]]*[A-Z][A-Z][[:space:]]*$/) {
        token=$1
        if (token != "OK" && token != "NA") standalone=token
      }
    }
    END { if (standalone) print standalone }
  '
}

parse_reg_wpa() {
  _value=$(tr -cd 'A-Za-z' | tr 'a-z' 'A-Z')
  case "$_value" in
    [A-Z][A-Z]) printf '%s' "$_value" ;;
  esac
}

read_reg() {
  _reg=""
  if command -v iw >/dev/null 2>&1; then
    _reg=$(iw reg get 2>/dev/null | parse_reg_iw)
  fi
  if [ -z "$_reg" ]; then
    _reg=$("$CMD_BIN" wifi get-country-code 2>/dev/null | parse_reg_cmd)
  fi
  if [ -z "$_reg" ] && command -v wpa_cli >/dev/null 2>&1; then
    _reg=$(wpa_cli -i wlan0 get country 2>/dev/null | parse_reg_wpa)
  fi
  printf '%s' "$_reg"
}

wifi_state_from_text() {
  _lower=$(printf '%s' "$1" | tr 'A-Z' 'a-z')
  case "$_lower" in
    *"wifi is disabled"*|*"wi-fi is disabled"*|*"wifi disabled"*|*"wi-fi disabled"*|*"wifi is off"*|*"wi-fi is off"*|*"wifi off"*|*"wi-fi off"*|*"wifistate: disabled"*|*"wifi state: disabled"*)
      printf '0' ;;
    *"wifi is enabled"*|*"wi-fi is enabled"*|*"wifi is connected"*|*"wi-fi is connected"*|*"wifi enabled"*|*"wi-fi enabled"*|*"wifi is on"*|*"wi-fi is on"*|*"wifi on"*|*"wi-fi on"*|*"wifistate: enabled"*|*"wifi state: enabled"*)
      printf '1' ;;
    *)
      printf 'unknown' ;;
  esac
}

infer_width_from_link() {
  [ -n "$ST_WIDTH" ] && return 0
  _freq_int=$(printf '%s' "$ST_FREQ" | sed -n 's/^\([0-9][0-9]*\).*/\1/p')
  [ -n "$_freq_int" ] || return 0
  [ "$_freq_int" -ge 5000 ] || return 0
  _rx_int=$(printf '%s' "$ST_RX" | sed -n 's/^\([0-9][0-9]*\).*/\1/p')
  _tx_int=$(printf '%s' "$ST_TX" | sed -n 's/^\([0-9][0-9]*\).*/\1/p')
  _max_rate=0
  [ -n "$_rx_int" ] && [ "$_rx_int" -gt "$_max_rate" ] && _max_rate="$_rx_int"
  [ -n "$_tx_int" ] && [ "$_tx_int" -gt "$_max_rate" ] && _max_rate="$_tx_int"
  # WCN3990 1x1 reaches 433 Mbps only at 80 MHz MCS9; some ROMs hide width.
  if [ "$_max_rate" -ge 400 ]; then
    ST_WIDTH=80
  fi
}

collect_status() {
  read_saved
  ST_REG=$(read_reg)
  ST_WIFI_ENABLED="unknown"
  ST_CONNECTED=0
  ST_SSID=""
  ST_FREQ=""
  ST_WIDTH=""
  ST_RX=""
  ST_TX=""
  ST_SIGNAL=""

  _cmd_status=$("$CMD_BIN" wifi status 2>/dev/null)
  if [ -n "$_cmd_status" ]; then
    ST_WIFI_ENABLED=$(wifi_state_from_text "$_cmd_status")
  fi
  if [ "$ST_WIFI_ENABLED" = "unknown" ] && command -v "$SETTINGS_BIN" >/dev/null 2>&1; then
    _wifi_on=$("$SETTINGS_BIN" get global wifi_on 2>/dev/null | tr -cd '01')
    case "$_wifi_on" in
      0|1) ST_WIFI_ENABLED="$_wifi_on" ;;
    esac
  fi

  if command -v iw >/dev/null 2>&1; then
    _iw_info=$(iw dev wlan0 info 2>/dev/null)
    ST_WIDTH=$(printf '%s\n' "$_iw_info" | sed -n 's/.*width:[[:space:]]*\([0-9][0-9]*\)[[:space:]]*MHz.*/\1/p' | head -n 1)
    _iw_link=$(iw dev wlan0 link 2>/dev/null)
    case "$_iw_link" in
      *"SSID:"*)
        ST_CONNECTED=1
        ST_WIFI_ENABLED=1
        ST_SSID=$(printf '%s\n' "$_iw_link" | sed -n 's/^[[:space:]]*SSID:[[:space:]]*//p' | head -n 1)
        ST_FREQ=$(printf '%s\n' "$_iw_link" | sed -n 's/^[[:space:]]*freq:[[:space:]]*\([0-9.]*\).*/\1/p' | head -n 1)
        ST_SIGNAL=$(printf '%s\n' "$_iw_link" | sed -n 's/^[[:space:]]*signal:[[:space:]]*//p' | head -n 1)
        ST_RX=$(printf '%s\n' "$_iw_link" | sed -n 's/^[[:space:]]*rx bitrate:[[:space:]]*//p' | head -n 1)
        ST_TX=$(printf '%s\n' "$_iw_link" | sed -n 's/^[[:space:]]*tx bitrate:[[:space:]]*//p' | head -n 1)
        _link_width=$(printf '%s %s\n' "$ST_RX" "$ST_TX" | sed -n 's/.*[^0-9]\([0-9][0-9]*\)MHz.*/\1/p' | head -n 1)
        [ -n "$_link_width" ] && ST_WIDTH="$_link_width"
        infer_width_from_link
        return 0
        ;;
    esac
  fi

  if [ -n "$_cmd_status" ]; then
    _ssid=$(printf '%s\n' "$_cmd_status" | sed -n 's/.*SSID: "\([^"]*\)".*/\1/p' | head -n 1)
    [ -n "$_ssid" ] || _ssid=$(printf '%s\n' "$_cmd_status" | sed -n 's/.*Wifi is connected to "\([^"]*\)".*/\1/p' | head -n 1)
    if [ -n "$_ssid" ] && [ "$_ssid" != "<unknown ssid>" ]; then
      ST_CONNECTED=1
      ST_WIFI_ENABLED=1
      ST_SSID="$_ssid"
      ST_FREQ=$(printf '%s\n' "$_cmd_status" | sed -n 's/.*Frequency:[[:space:]]*\([0-9][0-9]*\)MHz.*/\1/p' | head -n 1)
      _rx=$(printf '%s\n' "$_cmd_status" | sed -n 's/.*Rx Link speed:[[:space:]]*\([0-9.]*\)Mbps.*/\1/p' | head -n 1)
      _tx=$(printf '%s\n' "$_cmd_status" | sed -n 's/.*Tx Link speed:[[:space:]]*\([0-9.]*\)Mbps.*/\1/p' | head -n 1)
      _link=$(printf '%s\n' "$_cmd_status" | sed -n 's/.*Link speed:[[:space:]]*\([0-9.]*\)Mbps.*/\1/p' | head -n 1)
      [ -n "$_rx" ] || _rx="$_link"
      [ -n "$_tx" ] || _tx="$_link"
      [ -n "$_rx" ] && ST_RX="$_rx Mbps"
      [ -n "$_tx" ] && ST_TX="$_tx Mbps"
      _rssi=$(printf '%s\n' "$_cmd_status" | sed -n 's/.*RSSI:[[:space:]]*\(-[0-9][0-9]*\).*/\1/p' | head -n 1)
      [ -n "$_rssi" ] && ST_SIGNAL="$_rssi dBm"
      if [ -z "$ST_WIDTH" ]; then
        ST_WIDTH=$(printf '%s\n' "$_cmd_status" | sed -n 's/.*[Bb]andwidth:[[:space:]]*\([0-9][0-9]*\)[[:space:]]*MHz.*/\1/p; s/.*[Cc]hannel width:[[:space:]]*\([0-9][0-9]*\)[[:space:]]*MHz.*/\1/p; s/.*[Ww]idth:[[:space:]]*\([0-9][0-9]*\)[[:space:]]*MHz.*/\1/p' | head -n 1)
      fi
      infer_width_from_link
      return 0
    fi
  fi

  if command -v wpa_cli >/dev/null 2>&1; then
    _wpa_status=$(wpa_cli -i wlan0 status 2>/dev/null)
    case "$_wpa_status" in
      *"wpa_state=COMPLETED"*)
        _ssid=$(printf '%s\n' "$_wpa_status" | sed -n 's/^ssid=//p' | head -n 1)
        if [ -n "$_ssid" ]; then
          ST_CONNECTED=1
          ST_WIFI_ENABLED=1
          ST_SSID="$_ssid"
          ST_FREQ=$(printf '%s\n' "$_wpa_status" | sed -n 's/^freq=//p' | head -n 1)
          _signal_poll=$(wpa_cli -i wlan0 signal_poll 2>/dev/null)
          _speed=$(printf '%s\n' "$_signal_poll" | sed -n 's/^LINKSPEED=//p' | head -n 1)
          _rssi=$(printf '%s\n' "$_signal_poll" | sed -n 's/^RSSI=//p' | head -n 1)
          if [ -n "$_speed" ]; then
            ST_RX="$_speed Mbps"
            ST_TX="$_speed Mbps"
          fi
          [ -n "$_rssi" ] && ST_SIGNAL="$_rssi dBm"
          infer_width_from_link
        fi
        ;;
    esac
  fi
}

module_value() {
  [ -f "$MODDIR/module.prop" ] || return 0
  sed -n "s/^$1=//p" "$MODDIR/module.prop" 2>/dev/null | head -n 1
}

print_status() {
  _result="$1"
  _operation="$2"
  _source="$3"
  _target="$4"
  _message=$(one_line "$5")
  printf 'result=%s\n' "$_result"
  printf 'operation=%s\n' "$_operation"
  printf 'source=%s\n' "$_source"
  printf 'target=%s\n' "$_target"
  printf 'saved=%s\n' "$SAVED_CC"
  printf 'config_error=%s\n' "$CONFIG_ERROR"
  printf 'reg=%s\n' "${ST_REG:-unknown}"
  printf 'wifi_enabled=%s\n' "$ST_WIFI_ENABLED"
  printf 'connected=%s\n' "$ST_CONNECTED"
  printf 'freq_mhz=%s\n' "$ST_FREQ"
  printf 'width_mhz=%s\n' "$ST_WIDTH"
  printf 'rx=%s\n' "$(one_line "$ST_RX")"
  printf 'tx=%s\n' "$(one_line "$ST_TX")"
  printf 'signal=%s\n' "$(one_line "$ST_SIGNAL")"
  printf 'lock_active=%s\n' "$(lock_active)"
  printf 'version=%s\n' "$(module_value version)"
  printf 'version_code=%s\n' "$(module_value versionCode)"
  printf 'author=%s\n' "$(module_value author)"
  printf 'message=%s\n' "$_message"
  printf 'ssid=%s\n' "$(one_line "$ST_SSID")"
}

wait_for_wifi_state() {
  _want="$1"
  _deadline=$(( $(now_epoch) + STATE_TIMEOUT_SEC ))
  while :; do
    _out=$("$CMD_BIN" wifi status 2>/dev/null)
    _state=$(wifi_state_from_text "$_out")
    [ "$_state" = "$_want" ] && return 0
    [ "$_state" = "unknown" ] && return 0
    [ "$(now_epoch)" -ge "$_deadline" ] && return 1
    sleep "$POLL_SEC" 2>/dev/null || sleep 1
  done
}

set_wifi_state() {
  _want="$1"
  if [ "$_want" = "1" ]; then
    _cmd_word="enabled"
    _svc_word="enable"
  else
    _cmd_word="disabled"
    _svc_word="disable"
  fi
  trace_add "\$ cmd wifi set-wifi-enabled $_cmd_word"
  _out=$("$CMD_BIN" wifi set-wifi-enabled "$_cmd_word" 2>&1)
  _rc=$?
  [ -n "$_out" ] && trace_add "cmd wifi set-wifi-enabled output: $_out"
  trace_add "cmd wifi set-wifi-enabled $_cmd_word rc=$_rc"
  if [ "$_rc" -ne 0 ] && [ -n "$SVC_BIN" ]; then
    trace_add "\$ svc wifi $_svc_word"
    _out=$("$SVC_BIN" wifi "$_svc_word" 2>&1)
    _rc=$?
    [ -n "$_out" ] && trace_add "svc wifi output: $_out"
    trace_add "svc wifi $_svc_word rc=$_rc"
  fi
  [ "$_rc" -eq 0 ] || return 1
  wait_for_wifi_state "$_want"
}

force_country() {
  _target="$1"
  if [ "$_target" = "DISABLED" ]; then
    trace_add '$ cmd wifi force-country-code disabled'
    _out=$("$CMD_BIN" wifi force-country-code disabled 2>&1)
    _rc=$?
    [ -n "$_out" ] && trace_add "cmd wifi force-country-code output: $_out"
    trace_add "cmd wifi force-country-code disabled rc=$_rc"
    return "$_rc"
  fi
  trace_add "\$ cmd wifi force-country-code enabled $_target"
  _out=$("$CMD_BIN" wifi force-country-code enabled "$_target" 2>&1)
  _rc=$?
  [ -n "$_out" ] && trace_add "cmd wifi force-country-code output: $_out"
  trace_add "cmd wifi force-country-code enabled $_target rc=$_rc"
  [ "$_rc" -eq 0 ] || return "$_rc"
  if command -v wpa_cli >/dev/null 2>&1; then
    trace_add "\$ wpa_cli -i wlan0 driver COUNTRY $_target"
    _out=$(wpa_cli -i wlan0 driver COUNTRY "$_target" 2>&1)
    _wpa_rc=$?
    [ -n "$_out" ] && trace_add "wpa_cli driver COUNTRY output: $_out"
    trace_add "wpa_cli driver COUNTRY $_target rc=$_wpa_rc"
  fi
  return 0
}

wait_for_reg() {
  _target="$1"
  _deadline=$(( $(now_epoch) + REG_TIMEOUT_SEC ))
  while :; do
    _reg=$(read_reg)
    [ "$_reg" = "$_target" ] && return 0
    [ "$(now_epoch)" -ge "$_deadline" ] && return 1
    sleep "$POLL_SEC" 2>/dev/null || sleep 1
  done
}

wait_for_connection() {
  _deadline=$(( $(now_epoch) + RECONNECT_TIMEOUT_SEC ))
  while :; do
    collect_status
    [ "$ST_CONNECTED" -eq 1 ] && return 0
    [ "$ST_WIFI_ENABLED" = "0" ] && return 1
    [ "$(now_epoch)" -ge "$_deadline" ] && return 1
    sleep "$POLL_SEC" 2>/dev/null || sleep 1
  done
}

operation_label() {
  _operation="$1"
  _target="$2"
  case "$_operation" in
    apply)
      if [ "$_target" = "US" ]; then
        printf 'Unlock 5GHz (US)'
      else
        printf 'Set Region (%s)' "$_target"
      fi
      ;;
    reset) printf 'Reset Region (Auto)' ;;
    restart) printf 'Restart Wi-Fi' ;;
    clear-logs) printf 'Clear Logs' ;;
    record-error) printf 'Boot Error' ;;
    *) printf '%s' "$_operation" ;;
  esac
}

finish_operation() {
  _result="$1"
  _operation="$2"
  _source="$3"
  _target="$4"
  _message="$5"
  _rc="$6"
  collect_status
  case "$_result" in
    ok) _log_status="OK" ;;
    noop) _log_status="NOOP" ;;
    *) _log_status="ERR" ;;
  esac
  _detail="target=$_target, saved=$SAVED_CC, reg=${ST_REG:-unknown}, connected=$ST_CONNECTED"
  [ -n "$ST_FREQ" ] && _detail="$_detail, freq=${ST_FREQ}MHz"
  [ -n "$ST_WIDTH" ] && _detail="$_detail, width=${ST_WIDTH}MHz"
  [ -n "$_message" ] && _detail="$_detail, $_message"
  log_event_locked "$_source" "$(operation_label "$_operation" "$_target")" "$_log_status" "$_detail" || true
  print_status "$_result" "$_operation" "$_source" "$_target" "$_message"
  return "$_rc"
}

wait_for_boot_wifi_ready() {
  _deadline=$(( $(now_epoch) + BOOT_APPLY_TIMEOUT_SEC ))
  while { [ "$ST_WIFI_ENABLED" = "unknown" ] || { [ "$ST_WIFI_ENABLED" = "1" ] && [ -z "$ST_REG" ]; }; } && [ "$(now_epoch)" -lt "$_deadline" ]; do
    trace_add "boot WifiService not ready; waiting reg=${ST_REG:-unknown} wifi_enabled=$ST_WIFI_ENABLED connected=$ST_CONNECTED"
    sleep "$BOOT_RETRY_SEC" 2>/dev/null || sleep 1
    collect_status
  done
  trace_add "boot Wi-Fi state after wait: reg=${ST_REG:-unknown} wifi_enabled=$ST_WIFI_ENABLED connected=$ST_CONNECTED"
}

set_wifi_state_boot_retry() {
  _want="$1"
  _deadline=$(( $(now_epoch) + BOOT_APPLY_TIMEOUT_SEC ))
  while :; do
    if set_wifi_state "$_want"; then
      return 0
    fi
    collect_status
    [ "$ST_WIFI_ENABLED" = "$_want" ] && return 0
    [ "$(now_epoch)" -ge "$_deadline" ] && return 1
    trace_add "boot set-wifi-enabled $_want failed; retrying after WifiService settles"
    sleep "$BOOT_RETRY_SEC" 2>/dev/null || sleep 1
  done
}

set_wifi_state_for_source() {
  if [ "$2" = "boot" ]; then
    set_wifi_state_boot_retry "$1"
  else
    set_wifi_state "$1"
  fi
}

force_country_for_source() {
  if [ "$2" = "boot" ]; then
    force_country_boot_retry "$1"
    _rc=$?
    [ "$_rc" -eq 2 ] && return 0
    return "$_rc"
  fi
  force_country "$1"
}

force_country_boot_retry() {
  _target="$1"
  _deadline=$(( $(now_epoch) + BOOT_APPLY_TIMEOUT_SEC ))
  while :; do
    if force_country "$_target"; then
      return 0
    fi
    [ "$(now_epoch)" -ge "$_deadline" ] && return 1
    trace_add "boot force-country-code failed; retrying after WifiService settles"
    sleep "$BOOT_RETRY_SEC" 2>/dev/null || sleep 1
    collect_status
    if [ "$ST_WIFI_ENABLED" = "1" ]; then
      trace_add "boot Wi-Fi became enabled during retry; handing back to normal apply path"
      return 2
    fi
  done
}

apply_locked() {
  _target=$(normalize_cc "$1")
  _source="$2"
  _save="$3"
  _operation="$4"
  TRACE=""

  if ! valid_cc "$_target"; then
    finish_operation error "$_operation" "$_source" "${_target:-invalid}" "invalid country code" 2
    return $?
  fi

  collect_status
  _was_enabled="$ST_WIFI_ENABLED"
  _was_connected="$ST_CONNECTED"
  _current_reg="$ST_REG"
  trace_add "initial reg=${_current_reg:-unknown} wifi_enabled=$_was_enabled connected=$_was_connected"

  if [ "$_source" = "boot" ] && { [ "$_was_enabled" = "unknown" ] || { [ "$_was_enabled" = "1" ] && [ -z "$_current_reg" ]; }; }; then
    wait_for_boot_wifi_ready
    _was_enabled="$ST_WIFI_ENABLED"
    _was_connected="$ST_CONNECTED"
    _current_reg="$ST_REG"
  fi

  if [ "$_target" != "DISABLED" ] && [ "$_current_reg" = "$_target" ] && [ "$_was_enabled" != "0" ]; then
    if [ "$_save" -eq 1 ] && [ "$SAVED_CC" != "$_target" ]; then
      if ! write_saved "$_target"; then
        finish_operation error "$_operation" "$_source" "$_target" "failed to save country preference" 4
        return $?
      fi
    fi
    write_runtime_state "$_target" || true
    finish_operation noop "$_operation" "$_source" "$_target" "region already active" 0
    return $?
  fi

  if [ "$_target" = "DISABLED" ] && runtime_state_is "DISABLED"; then
    if [ "$_save" -eq 1 ] && [ "$SAVED_CC" != "DISABLED" ]; then
      if ! write_saved "DISABLED"; then
        finish_operation error "$_operation" "$_source" "$_target" "failed to save country preference" 4
        return $?
      fi
    fi
    finish_operation noop "$_operation" "$_source" "$_target" "country override already cleared" 0
    return $?
  fi

  _deferred_verify=0
  if [ "$_was_enabled" = "1" ]; then
    if ! set_wifi_state_for_source 0 "$_source"; then
      set_wifi_state_for_source 1 "$_source" >/dev/null 2>&1 || true
      finish_operation error "$_operation" "$_source" "$_target" "failed to disable Wi-Fi" 4
      return $?
    fi
    if ! force_country_for_source "$_target" "$_source"; then
      if ! set_wifi_state_for_source 1 "$_source"; then
        finish_operation error "$_operation" "$_source" "$_target" "force-country-code failed and Wi-Fi could not be restored" 5
        return $?
      fi
      finish_operation error "$_operation" "$_source" "$_target" "force-country-code failed" 4
      return $?
    fi
    if ! set_wifi_state_for_source 1 "$_source"; then
      finish_operation error "$_operation" "$_source" "$_target" "Wi-Fi could not be restored" 5
      return $?
    fi
    force_country "$_target" >/dev/null 2>&1 || true
  elif [ "$_was_enabled" = "0" ]; then
    if ! force_country "$_target"; then
      finish_operation error "$_operation" "$_source" "$_target" "force-country-code failed" 4
      return $?
    fi
    _deferred_verify=1
  else
    if [ "$_source" = "boot" ]; then
      force_country_boot_retry "$_target"
      _force_rc=$?
      if [ "$_force_rc" -eq 2 ]; then
        # WifiService recovered; finish through the normal enabled path.
        if ! set_wifi_state_boot_retry 0; then
          set_wifi_state_boot_retry 1 >/dev/null 2>&1 || true
          finish_operation error "$_operation" "$_source" "$_target" "failed to disable Wi-Fi" 4
          return $?
        fi
        if ! force_country_for_source "$_target" boot; then
          if ! set_wifi_state_boot_retry 1; then
            finish_operation error "$_operation" "$_source" "$_target" "force-country-code failed and Wi-Fi could not be restored" 5
            return $?
          fi
          finish_operation error "$_operation" "$_source" "$_target" "force-country-code failed" 4
          return $?
        fi
        if ! set_wifi_state_boot_retry 1; then
          finish_operation error "$_operation" "$_source" "$_target" "Wi-Fi could not be restored" 5
          return $?
        fi
        force_country "$_target" >/dev/null 2>&1 || true
      elif [ "$_force_rc" -ne 0 ]; then
        finish_operation error "$_operation" "$_source" "$_target" "force-country-code failed" 4
        return $?
      fi
    elif ! force_country "$_target"; then
      finish_operation error "$_operation" "$_source" "$_target" "force-country-code failed" 4
      return $?
    fi
    if [ "$_target" != "DISABLED" ] && ! wait_for_reg "$_target"; then
      if set_wifi_state 0; then
        force_country "$_target" >/dev/null 2>&1 || true
        if ! set_wifi_state 1; then
          finish_operation error "$_operation" "$_source" "$_target" "Wi-Fi could not be restored" 5
          return $?
        fi
        force_country "$_target" >/dev/null 2>&1 || true
      fi
    fi
  fi

  if [ "$_target" != "DISABLED" ] && [ "$_deferred_verify" -eq 0 ]; then
    if ! wait_for_reg "$_target"; then
      finish_operation error "$_operation" "$_source" "$_target" "regulatory domain mismatch after apply" 4
      return $?
    fi
  fi

  if [ "$_was_connected" -eq 1 ] && [ "$_was_enabled" = "1" ]; then
    if ! wait_for_connection; then
      trace_add "reconnect not confirmed within ${RECONNECT_TIMEOUT_SEC}s"
    fi
  fi

  if [ "$_save" -eq 1 ]; then
    if ! write_saved "$_target"; then
      finish_operation error "$_operation" "$_source" "$_target" "region applied but preference could not be saved" 4
      return $?
    fi
  fi
  write_runtime_state "$_target" || true

  if [ "$_deferred_verify" -eq 1 ]; then
    _message="region applied; verification deferred while Wi-Fi is off"
  elif [ "$_target" = "DISABLED" ]; then
    _message="country override cleared"
  else
    _message="region applied"
  fi
  finish_operation ok "$_operation" "$_source" "$_target" "$_message" 0
  return $?
}

restart_locked() {
  _source="$1"
  TRACE=""
  read_saved
  _target="$SAVED_CC"
  collect_status
  _was_enabled="$ST_WIFI_ENABLED"
  _was_connected="$ST_CONNECTED"
  trace_add "restart saved=$_target wifi_enabled=$_was_enabled connected=$_was_connected"

  if [ "$_was_enabled" = "1" ]; then
    if ! set_wifi_state 0; then
      set_wifi_state 1 >/dev/null 2>&1 || true
      finish_operation error restart "$_source" "$_target" "failed to disable Wi-Fi" 4
      return $?
    fi
  fi

  if ! force_country "$_target"; then
    if [ "$_was_enabled" = "1" ]; then
      set_wifi_state 1 >/dev/null 2>&1 || true
    fi
    finish_operation error restart "$_source" "$_target" "force-country-code failed" 4
    return $?
  fi

  if ! set_wifi_state 1; then
    finish_operation error restart "$_source" "$_target" "Wi-Fi could not be enabled" 5
    return $?
  fi
  force_country "$_target" >/dev/null 2>&1 || true

  if [ "$_target" != "DISABLED" ] && ! wait_for_reg "$_target"; then
    finish_operation error restart "$_source" "$_target" "regulatory domain mismatch after restart" 4
    return $?
  fi

  if [ "$_was_connected" -eq 1 ]; then
    wait_for_connection || trace_add "reconnect not confirmed within ${RECONNECT_TIMEOUT_SEC}s"
  fi
  write_runtime_state "$_target" || true
  finish_operation ok restart "$_source" "$_target" "Wi-Fi restarted" 0
  return $?
}

usage() {
  printf '%s\n' \
    'Usage:' \
    '  wifictl.sh status' \
    '  wifictl.sh apply [CC] [--source SOURCE] [--save|--no-save]' \
    '  wifictl.sh reset [--source SOURCE] [--save|--no-save]' \
    '  wifictl.sh restart [--source SOURCE]' \
    '  wifictl.sh clear-logs [--source SOURCE]' >&2
}

main() {
  _command="${1:-status}"
  [ "$#" -gt 0 ] && shift
  _source="cli"
  _save=-1
  _target=""
  _message=""

  while [ "$#" -gt 0 ]; do
    case "$1" in
      --source)
        [ "$#" -ge 2 ] || { usage; return 2; }
        _source="$2"
        shift 2
        ;;
      --save)
        _save=1
        shift
        ;;
      --no-save)
        _save=0
        shift
        ;;
      --)
        shift
        ;;
      -*)
        usage
        return 2
        ;;
      *)
        if [ "$_command" = "record-error" ]; then
          if [ "$_source" = "cli" ]; then
            _source="$1"
          elif [ -z "$_message" ]; then
            _message="$1"
          else
            _message="$_message $1"
          fi
        elif [ -z "$_target" ]; then
          _target="$1"
        else
          usage
          return 2
        fi
        shift
        ;;
    esac
  done

  valid_source "$_source" || _source="cli"
  read_saved

  case "$_command" in
    status)
      collect_status
      print_status ok status "$_source" "$SAVED_CC" "status collected"
      return 0
      ;;
    saved)
      printf '%s\n' "$SAVED_CC"
      return 0
      ;;
    apply|reset|restart|clear-logs|record-error)
      if ! acquire_lock "$_source" "$_command"; then
        collect_status
        print_status error "$_command" "$_source" "${_target:-$SAVED_CC}" "another Wi-Fi operation is still running"
        return 3
      fi
      case "$_command" in
        apply)
          [ -n "$_target" ] || _target="$SAVED_CC"
          [ "$_save" -ge 0 ] || _save=0
          apply_locked "$_target" "$_source" "$_save" apply
          return $?
          ;;
        reset)
          [ "$_save" -ge 0 ] || _save=1
          apply_locked DISABLED "$_source" "$_save" reset
          return $?
          ;;
        restart)
          restart_locked "$_source"
          return $?
          ;;
        clear-logs)
          TRACE=""
          : > "$LOGFILE" || return 4
          chmod 0600 "$LOGFILE" 2>/dev/null || true
          collect_status
          print_status ok clear-logs "$_source" "$SAVED_CC" "logs cleared"
          return 0
          ;;
        record-error)
          TRACE=""
          [ -n "$_message" ] || _message="unknown error"
          finish_operation error record-error "$_source" "$SAVED_CC" "$_message" 4
          return $?
          ;;
      esac
      ;;
    *)
      usage
      return 2
      ;;
  esac
}

main "$@"
exit $?

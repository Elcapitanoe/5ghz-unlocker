v1.0.5 (105)
- Added shared `wifictl.sh` core with region whitelist, operation lock, atomic preference writes, and idempotent no-op handling.
- Boot now waits for WifiService, retries transient `rc=255` failures, and records useful error traces.
- Removed the installer device guard. The vendor overlay is generated from the stock `WCNSS_qcom_cfg.ini`, patching only `g11dSupportEnabled=0` and `gEnableBypass11d=1`.
- Action now applies the saved region instead of resetting it to `US`. `ID` forces Indonesia; Reset clears the override.
- WebUI status is truthful about disconnected, partial, mismatched, and actual 80 MHz states. Taps paint feedback immediately, bridge calls are serialized, logs load lazily, and all action buttons show spinner feedback.
- Logs stay private (`0600`) and no longer store SSIDs.
- Updated author to `Elcapitanoe` and hardened CI, release, and package validation.

v1.0.4 (104)
- Added a Logs tab with refresh and clear controls.
- Persisted WebUI and Action execution history in `exec.log` and preserved it across upgrades.
- Updated the WebUI to native KernelSU APIs and dynamic theming.
- Fixed regulatory-domain parsing and live version display.

v1.0.3 (103)
- Fixed Action execution paths and Wi-Fi command sequencing.
- Added `cmd wifi` and `wpa_cli` fallbacks when `iw` is unavailable.
- Improved WebUI connection status and link-speed layout.

v1.0.2 (102)
- Added `updateJson` for in-app module updates.
- Preserved saved country preference across upgrades.
- Improved regulatory-domain parsing, status checks, and WebUI safe-area support.

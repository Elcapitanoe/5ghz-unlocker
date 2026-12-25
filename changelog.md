v1.0.6
- Refined WebUI layout with segmented cards, connected button groups, `48×48 px` touch targets, better top/bottom safe-area spacing, normalized `MHz`/`GHz` spacing, and a softer tonal palette for dark and light modes.
- Home now distinguishes active/synced, pending/mismatch, and stock/idle banner states, downgrades the quick CTA to outlined `Re-apply (US)` when synced, removes duplicated `80 MHz` from `Link Speed`, matches the 4-bar signal icon to other list icons, and displays signal percentage alongside dBm.
- Region moved `Refresh` to the top app bar, simplified the selector to 4 regions (`US`, `SG`, `JP`, `ID`) with full country names, clarified immediate and boot-time apply behavior, switched `Restart Wi-Fi` to a single tonal button, and added a `Current State` summary card.
- Logs now group entries by date with `tabular-nums` timestamps, collapse raw parameters/traces into a monospace block, fix chevron direction, add separate `Status` and `Source` filter groups, differentiate `OK`/`NOOP`/`WARN`/`ERR` badges, and add a confirmation dialog before clearing logs.
- Options shortened the repository link, placed `/vendor/etc/wifi/WCNSS_qcom_cfg.ini` in a monospace container with a copy button, downgraded `Reset to Stock (Auto)` to tonal danger with a confirmation dialog, and updated the fallback version to `1.0.6 (106)`.

v1.0.5
- Added shared `wifictl.sh` core with region whitelist, operation lock, atomic preference writes, and idempotent no-op handling.
- Boot now waits for WifiService, retries transient `rc=255` failures, and records useful error traces.
- Removed the installer device guard. The vendor overlay is generated from the stock `WCNSS_qcom_cfg.ini`, patching only `g11dSupportEnabled=0` and `gEnableBypass11d=1`.
- Action now applies the saved region instead of resetting it to `US`. `ID` forces Indonesia; Reset clears the override.
- WebUI status is truthful about disconnected, partial, mismatched, and actual 80 MHz states. Taps paint feedback immediately, bridge calls are serialized, logs load lazily, and all action buttons show spinner feedback.
- Logs stay private (`0600`) and no longer store SSIDs.
- Updated author to `Elcapitanoe` and hardened CI, release, and package validation.

v1.0.4
- Added a Logs tab with refresh and clear controls.
- Persisted WebUI and Action execution history in `exec.log` and preserved it across upgrades.
- Updated the WebUI to native KernelSU APIs and dynamic theming.
- Fixed regulatory-domain parsing and live version display.

v1.0.3
- Fixed Action execution paths and Wi-Fi command sequencing.
- Added `cmd wifi` and `wpa_cli` fallbacks when `iw` is unavailable.
- Improved WebUI connection status and link-speed layout.

v1.0.2
- Added `updateJson` for in-app module updates.
- Preserved saved country preference across upgrades.
- Improved regulatory-domain parsing, status checks, and WebUI safe-area support.

## v1.0.6 - December 25, 2026
- Refined WebUI layout with segmented cards, connected button groups, `48×48 px` touch targets, better top/bottom safe-area spacing, normalized `MHz`/`GHz` spacing, and a softer tonal palette for dark and light modes.
- Home now distinguishes active/synced, pending/mismatch, and stock/idle banner states, downgrades the quick CTA to outlined `Re-apply (US)` when synced, removes duplicated `80 MHz` from `Link Speed`, matches the 4-bar signal icon to other list icons, and displays signal percentage alongside dBm.
- Region moved `Refresh` to the top app bar, simplified the selector to 4 regions (`US`, `SG`, `JP`, `ID`) with full country names, clarified immediate and boot-time apply behavior, switched `Restart Wi-Fi` to a single tonal button, and added a `Current State` summary card.
- Logs now group entries by date with `tabular-nums` timestamps, collapse raw parameters/traces into a monospace block, fix chevron direction, add separate `Status` and `Source` filter groups, differentiate `OK`/`NOOP`/`WARN`/`ERR` badges, and add a confirmation dialog before clearing logs.
- Options shortened the repository link, placed `/vendor/etc/wifi/WCNSS_qcom_cfg.ini` in a monospace container with a copy button, downgraded `Reset to Stock (Auto)` to tonal danger with a confirmation dialog, and updated the fallback version to `1.0.6`.

## v1.0.5 - December 15, 2026
- Added shared `wifictl.sh` core with region whitelist, operation lock, atomic preference writes, and idempotent no-op handling.
- Boot now waits for WifiService, retries transient `rc=255` failures, and records useful error traces.
- Removed the installer device guard. The vendor overlay is generated from the stock `WCNSS_qcom_cfg.ini`, patching only `g11dSupportEnabled=0` and `gEnableBypass11d=1`.
- Action now applies the saved region instead of resetting it to `US`. `ID` forces Indonesia; Reset clears the override.
- WebUI status is truthful about disconnected, partial, mismatched, and actual 80 MHz states. Taps paint feedback immediately, bridge calls are serialized, logs load lazily, and all action buttons show spinner feedback.
- Logs stay private (`0600`) and no longer store SSIDs.
- Updated author to `Elcapitanoe`.

## v1.0.4 - December 14, 2026
- Added a Logs tab with refresh and clear controls, plus a raw trace viewer.
- Persisted WebUI and Action execution history in `exec.log` and preserved it across upgrades.
- Updated the WebUI to native KernelSU APIs, Monet dynamic theming, and event delegation.
- Fixed regulatory-domain parsing, live version display, and installer handling of `webroot` permissions and SELinux context on KernelSU and APatch.
- Streamlined WebUI polling, shell checks, and trace cleanup.

## v1.0.3 - December 12, 2026
- Fixed Action and boot execution paths, Android `system`/`vendor` `PATH` handling, and Wi-Fi command sequencing.
- Added `cmd wifi` and `wpa_cli` fallbacks when `iw` is unavailable, so status no longer shows blank fields or a false disconnected state.
- Improved WebUI connection status and left-aligned the RX/TX link-speed rows.

## v1.0.2 - December 7, 2026
- Added `updateJson` for in-app module updates.
- Added `customize.sh` to preserve the saved country preference across upgrades and set script permissions.
- Improved regulatory-domain parsing, status checks, WebUI safe-area support, dynamic version detection, and busy-state handling.

## v1.0.1 - December 6, 2026
- Optimized shell scripts: Action reuses a single `iw link` result, boot normalizes the saved country code, Wi-Fi state checks use `cmd wifi status`, and boot waits are shorter.
- WebUI action buttons now lock while an operation is running, region values are validated against a whitelist, Wi-Fi actions share one error-handling path, and bridge output is decoded as UTF-8.
- Centralized the displayed WebUI version and clarified that `ID` means stock/no override.

## v1.0.0 - December 5, 2026
- Initial release for Redmi Note 10 Pro (`sweet`) on Magisk, KernelSU, and APatch.
- Shipped a static vendor overlay for `WCNSS_qcom_cfg.ini` with `g11dSupportEnabled=0` and `gEnableBypass11d=1`.
- Boot service re-applies the saved region (`US` by default); Module Action applies `US` and prints the live connection status.
- KernelSU WebUI with Home, Region, and Options tabs, `US`/`SG`/`JP`/`GB`/`ID` region selection, English/Indonesia language options, and theme switching.

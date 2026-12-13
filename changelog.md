v1.0.4 (104)
Added a Logs tab in the KernelSU WebUI between Region and Options with a minimalist, readable entry layout.
Persisted all execution actions from both WebUI buttons (`Unlock 5GHz`, country overrides, `Restart Wi-Fi`, `Reset`) and CLI (`action.sh`) permanently in `exec.log`, with on-demand refresh and clear controls.
Updated `customize.sh` to preserve `exec.log` across module upgrades and avoid overriding `webroot` permissions/SELinux context on KernelSU and APatch.
Upgraded KernelSU WebUI (`webroot/index.html`) to native 2026 APIs with `/internal/colors.css` Monet dynamic theming, `ksu.moduleInfo()`, `ksu.enableEdgeToEdge()`, and `ksu.fullScreen()`.
Refactored WebUI event handling to `addEventListener` delegation, fixed `parseReg()` ignoring `OK`/`NA` tokens from `wpa_cli`, and updated `moduleVer` directly without full DOM re-renders.
Stripped unused comments from `WCNSS_qcom_cfg.ini` and `update-binary`, and refined `README.md` and WebUI copy for clarity.

v1.0.3 (103)
Fixed `action.sh` CLI execution by exporting Android `system`/`vendor` paths, using `cmd wifi set-wifi-enabled` with `svc wifi` fallback, applying `force-country-code` and `wpa_cli` in the right sequence, and removing silent output suppression on errors.
Fixed KernelSU WebUI (`webroot/index.html`) showing `Disconnected` and blank Wi-Fi fields when `iw` is unavailable by adding `cmd wifi status`, `cmd wifi get-country-code`, and `wpa_cli` fallbacks.
Left-aligned WebUI Link Speed rows as `RX:` and `TX:`.

v1.0.2 (102)
Added `updateJson` support for automatic in-app updates in KernelSU, APatch, and Magisk.
Added `customize.sh` to preserve saved `country.conf` across module upgrades and enforce proper script permissions.
Optimized `service.sh` and `action.sh` regulatory domain parsing and Wi-Fi status checks.
Upgraded KernelSU WebUI (`webroot/index.html`) with native `/internal/insets.css` edge-to-edge safe-area support, dynamic `module.prop` version detection, and safer busy-state handling.
# 5GHz Unlocker

A Magisk, KernelSU, and APatch module by **Elcapitanoe** only for **Redmi Note 10 Pro / Pro Max (`sweet` / `sweetin`)** that unlocks 5 GHz 80 MHz channel width (up to 433 Mbps on WCN3990) when regional limits cap the phone at 20 MHz (96 Mbps).

## What It Does

- Overrides the Wi-Fi regulatory country code (`US` by default) so 5 GHz 80 MHz channels can work when the stock regional table limits the phone to 20 MHz.
- Generates the vendor Wi-Fi overlay from the device's stock `WCNSS_qcom_cfg.ini` during installation and patches only:
  - `g11dSupportEnabled=0`
  - `gEnableBypass11d=1`
- Re-applies the saved country code after boot with bounded waiting, Wi-Fi service stability checks, bounded retries if WifiService is not ready yet, and an idempotent no-op when the target region is already active.
- Uses one shared `wifictl.sh` core for boot, Module Action, WebUI, restart, reset, status, logging, and uninstall cleanup.
- Serializes Wi-Fi operations with a lock so boot, Action, and WebUI cannot toggle Wi-Fi at the same time.
- Keeps persistent logs private (`0600`) and does not store SSIDs in `exec.log`.
- Includes a **Module Action** script and a native **KernelSU WebUI**.

## Screenshots

<p align="center">
  <img src="images/home.jpg" alt="Home" width="24%" />
  <img src="images/region.jpg" alt="Region" width="24%" />
  <img src="images/logs.jpg" alt="Logs" width="24%" />
  <img src="images/options.jpg" alt="Options" width="24%" />
</p>

## Requirements

- **Device:** Xiaomi Redmi Note 10 Pro / Pro Max (`sweet` / `sweetin`, `WCN3990`)
- **Root:** Magisk v20.4+, KernelSU / KernelSU Next, or APatch
- **No device guard:** The installer does not reject a device based on codename or identity properties. Identity evidence cannot guarantee correct installation across every custom ROM, including port ROMs.
- **Tested:** PixelOS on `sweet` with KernelSU and NoMount. Other ROM and root-manager combinations are not guaranteed.

## Installation

1. Download `5GHz-Unlocker-SWEET-vX.X.X.zip` from [Releases](../../releases).
2. Flash the zip in **Magisk**, **KernelSU**, or **APatch**.
3. Reboot the phone.

During installation, the module reads the stock vendor Wi-Fi configuration, preserves unrelated ROM values, and generates the overlay with only the two approved regulatory patches. There is intentionally no device guard because codename and identity evidence cannot guarantee correct installation across every custom ROM. The intended target remains Redmi Note 10 Pro / Pro Max (`sweet`/`sweetin`); there is no guarantee for every custom ROM or device, and installation on another device is at the user's own risk. Installation aborts only if the stock configuration cannot be found or validated.

## Usage

### Action Button (Magisk / KernelSU / APatch)

Tap **Action** on the **5GHz Unlocker** card to apply the saved region and print the live connection status. Action does not silently reset a saved non-US preference to `US`. If the saved region is already active, it exits as a no-op without disconnecting Wi-Fi.

### WebUI (KernelSU / APatch / KsuWebUI)

Tap **WebUI** on the **5GHz Unlocker** module card:

- **Home:** Check the chipset, active regulatory domain, Wi-Fi network, frequency, channel width, signal, and RX/TX link speed. **Unlock 5GHz (US)** explicitly applies and saves `US`.
- **Region:** Switch between `US`, `SG`, `JP`, `GB`, or `ID`. `ID` forces the Indonesian regulatory domain. The saved choice is applied again after boot.
- **Logs:** Review bounded execution history from boot, WebUI, Action, restart, reset, and uninstall cleanup, or clear saved logs.
- **Options:** Switch language (`English` / `Indonesia`), change theme (`System` / `Dark` / `Light`), or reset to stock.

The Home banner only claims **5 GHz 80 MHz** when the active region matches the saved target and the live link is actually on 5 GHz with 80 MHz width. A 2.4 GHz link, 20 MHz link, unknown width, disconnected state, or region mismatch is shown as partial, disconnected, or mismatched instead.

## Reset and Removal

- **Reset to Stock (Auto)** clears the forced country-code override and saves `DISABLED`.
- `ID` is different from reset: `ID` forces Indonesia, while reset removes the override.
- Uninstall cleanup clears the runtime country override and restores Wi-Fi if it had to be toggled.
- Removing the generated vendor-config overlay still requires disabling or removing the module and rebooting.

## Notes

- For stable 80 MHz speeds (433 Mbps), set the router's 5 GHz band to a non-DFS channel such as **36-48** or **149-161** with **80 MHz** channel width.
- A forced region can expose channels or transmit rules that differ from local regulations. Use a router channel that is legal in your location.
- The module does not run a resident daemon or periodic polling process after boot application finishes.


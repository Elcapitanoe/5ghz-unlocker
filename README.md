# 5GHz Unlocker

A Magisk, KernelSU, and APatch module for **Redmi Note 10 Pro (`sweet`)** that unlocks 5 GHz 80 MHz channel width (up to 433 Mbps on WCN3990) when regional limits cap your phone at 20 MHz (96 Mbps).

## What It Does

- Overrides the Wi-Fi regulatory country code (`US` by default) so 5 GHz 80 MHz channels work regardless of your router's region setting.
- Disables 802.11d (`g11dSupportEnabled=0`) so routers broadcasting `ID` cannot force your phone back to 20 MHz.
- Re-applies your saved country code automatically on every boot.
- Includes a **Module Action** script for Magisk and a native **KernelSU WebUI**.

## Screenshots

| Home | Region | Options |
| :---: | :---: | :---: |
| <img src="images/home.png" alt="Home" width="250" /> | <img src="images/region.png" alt="Region" width="250" /> | <img src="images/options.png" alt="Options" width="250" /> |

## Requirements

- **Device:** Xiaomi Redmi Note 10 Pro (`sweet`, `WCN3990`)
- **Root:** Magisk v20.4+, KernelSU / KernelSU Next, or APatch

## Installation

1. Download `5GHz-Unlocker-SWEET-vX.X.X.zip` from [Releases](../../releases).
2. Flash the zip in **Magisk**, **KernelSU**, or **APatch**.
3. Reboot your phone.

## Usage

### Action Button (Magisk / KernelSU / APatch)
Tap **Action** on the **5GHz Unlocker** card in your Modules tab to switch the region to `US`, restart Wi-Fi, and print the live connection status.

### WebUI (KernelSU / APatch / KsuWebUI)
Tap **WebUI** on the **5GHz Unlocker** module card:
- **Home:** Check your chipset, active regulatory domain, Wi-Fi network, channel, and RX/TX link speed, or tap **Unlock 5GHz** to apply `US` in one tap.
- **Region:** Switch between `US`, `SG`, `JP`, `GB`, or `ID` (stock behavior) and save it across reboots.
- **Logs:** Review execution history from both the WebUI and `action.sh`, or clear saved logs.
- **Options:** Switch language (`English` / `Indonesia`), change theme (`System` / `Dark` / `Light`), or reset back to stock.

## Notes

- For stable 80 MHz speeds (433 Mbps), set your router's 5 GHz band to a non-DFS channel such as **36-48** or **149-161** with **80 MHz** channel width.
- To revert all changes, disable or remove the module in your root manager and reboot.

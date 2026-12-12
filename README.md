# 5GHz Unlocker

A Magisk, KernelSU, and APatch module for **Redmi Note 10 Pro (`sweet`)** to unlock 5 GHz 80 MHz channel width (up to 433 Mbps on WCN3990) when your phone is locked to 20 MHz (96 Mbps) by regional regulatory limits.

## What It Does

- Overrides the Wi-Fi regulatory country code (`US` by default) so 5 GHz 80 MHz channels work regardless of your router's region setting.
- Keeps 802.11d (`g11dSupportEnabled=0`) disabled so routers broadcasting `ID` cannot force your phone back to 20 MHz.
- Re-applies your chosen country code automatically on every boot.
- Includes both a **Module Action** script (for Magisk / non-WebUI users) and a native **KernelSU WebUI**.

## Screenshots

| Home | Region | Options |
| :---: | :---: | :---: |
| <img src="images/home.png" alt="Home" width="250" /> | <img src="images/region.png" alt="Region" width="250" /> | <img src="images/options.png" alt="Options" width="250" /> |

## Requirements

- **Device:** Xiaomi Redmi Note 10 Pro (`sweet`, `WCN3990`)
- **Root:** Magisk v20.4+, KernelSU / KernelSU Next, or APatch

## Installation

1. Download `5GHz-Unlocker-SWEET-vX.X.X.zip` from the [Releases](../../releases) page.
2. Flash the zip in **Magisk**, **KernelSU**, or **APatch**.
3. Reboot your phone.

## How to Use

### Option 1: Action Button (Magisk / KernelSU / APatch)
If you do not use a WebUI manager, simply tap the **Action** button on the **5GHz Unlocker** card in your Modules tab. It will set the region to `US`, restart Wi-Fi, and print the live connection status in the terminal window.

### Option 2: WebUI (KernelSU / APatch / KsuWebUI)
Open the **WebUI** button on the **5GHz Unlocker** module card:
- **Home:** View your active chipset, regulatory domain, Wi-Fi network, channel, and RX/TX link speed, or tap **Unlock 5GHz** to apply `US` and reconnect in one tap.
- **Region:** Switch between `US`, `SG`, `JP`, `GB`, or `ID` (stock/no override) and save it for future boots.
- **Logs:** Inspect persistent execution history from both WebUI actions and CLI (`action.sh`), or clear saved logs.
- **Options:** Change interface language (`English` / `Indonesia`), switch theme (`System` / `Dark` / `Light`), or reset back to default.

## Notes

- For the best 80 MHz stability (433 Mbps), set your router's 5 GHz band to a non-DFS channel such as **36-48** or **149-161** with **80 MHz** channel width.
- To revert all changes, disable or remove the module in your root manager and reboot.

<p align="center">
  <img src="docs/banner.png" alt="MacFan Pro – native fan control for Apple Silicon Macs" width="100%">
</p>

<p align="center">
  <a href="https://github.com/4eu3/macfan-pro/releases/latest"><img src="https://img.shields.io/github/v/release/4eu3/macfan-pro?style=flat-square&color=34c759&label=release" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Apple%20Silicon-arm64-0a84ff?style=flat-square" alt="Apple Silicon">
  <img src="https://img.shields.io/badge/Swift-5.10%2B-f05138?style=flat-square&logo=swift&logoColor=white" alt="Swift">
  <a href="https://github.com/4eu3/macfan-pro/actions/workflows/build.yml"><img src="https://github.com/4eu3/macfan-pro/actions/workflows/build.yml/badge.svg" alt="Build"></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-34c759?style=flat-square" alt="MIT license"></a>
</p>

<h3 align="center">Quiet when it can be. Cool when it matters.</h3>

<p align="center">
  A native macOS menu-bar app for real SMC temperature monitoring and fan control on Apple Silicon.
</p>

<p align="center">
  <a href="https://github.com/4eu3/macfan-pro/releases/latest"><b>Download</b></a> ·
  <a href="#-features">Features</a> ·
  <a href="#-installation">Installation</a> ·
  <a href="#-build-from-source">Build</a> ·
  <a href="README.ru.md">Русский</a>
</p>

---

## Why MacFan Pro?

<table>
<tr>
<td width="33%" valign="top">
<h3>🌡️ Real SMC data</h3>
Reads the same AppleSMC sensors used by macOS: CPU cores, GPU clusters, memory proximity, SSD, power supply, wireless and more. No made-up “CPU temperature”.
</td>
<td width="33%" valign="top">
<h3>🎛️ Actual fan control</h3>
System, Max and Auto Max modes backed by a minimal privileged helper. Rules react to any sensor, with gradual ramping and a 15-second safety watchdog.
</td>
<td width="33%" valign="top">
<h3>🪶 Native & lightweight</h3>
SwiftUI + AppKit, a small C SMC bridge and no Electron. Lives in the menu bar, starts fast and stays out of your way.
</td>
</tr>
</table>

<p align="center">
  <img src="docs/main.png" alt="MacFan Pro main window" width="92%">
</p>

## ✨ Features

| | |
|---|---|
| **Menu bar dashboard** | CPU and GPU temperatures plus live fan RPM, with vertical/horizontal layout, short titles and threshold colors. |
| **Detailed sensor view** | All discovered SMC temperature sensors grouped by CPU, GPU, enclosure, drives, logic board, memory, power and wireless. Historical max markers included. |
| **Fan modes** | `System` (macOS control), `Max` (full speed), `Auto Max` (sensor rules) and manual percentage when enabled. |
| **Auto Max rules** | “Set Main Fan to 100% when Highest CPU is above 80 °C” — chain multiple rules, pick any sensor and ramp smoothly. |
| **Safety first** | Restores system fan control on quit, on sleep (optional) and after 15 seconds without a heartbeat from the app. |
| **Full settings** | Launch at login, run mode, update interval, global hotkeys, °C/°F, menu bar content, notifications, SMTP e-mail, CSV logging and helper management. |
| **Diagnostics** | Fan health, sensor health, battery presence and last-shutdown status at a glance. |
| **Privacy** | No analytics, no tracking, no cloud account. Everything stays on your Mac. |

<table>
<tr>
<td width="40%" valign="top">
<img src="docs/popover.png" alt="MacFan Pro popover" width="100%">
</td>
<td width="60%" valign="top">
<img src="docs/settings-fan.png" alt="MacFan Pro fan settings" width="100%">
</td>
</tr>
<tr>
<td align="center"><sub>The menu bar popover: CPU, GPU, RPM and fan mode.</sub></td>
<td align="center"><sub>Auto Max rules and helper status.</sub></td>
</tr>
</table>

## 🚀 Installation

1. Download the latest **`MacFanPro-1.0.0.zip`** from [Releases](https://github.com/4eu3/macfan-pro/releases/latest).
2. Move `MacFanPro.app` to `/Applications`.
3. Launch it. The build is ad-hoc signed and not notarized, so on first launch use **Right-click → Open** if macOS asks.
4. Click the MacFan Pro item in the menu bar.

> **Fan control requires the helper.** Open **Settings → Fan → Install Fan Helper…**, enter your administrator password, and the helper is installed as a launch daemon. Temperatures and fan speed are readable without it, but fan control stays read-only until it is installed.

### What gets installed

| Path | Purpose |
|---|---|
| `/Library/PrivilegedHelperTools/com.macfanpro.helper` | Small root daemon that writes the two fan SMC keys. |
| `/Library/LaunchDaemons/com.macfanpro.helper.plist` | Launchd definition for the helper. |
| `/var/run/com.macfanpro.helper.sock` | Local Unix socket, limited to the console user. |

Remove it from **Settings → Fan → Remove Helper…** or run:

```bash
sudo /Applications/MacFanPro.app/Contents/Resources/uninstall-helper.sh
```

### Safety notes

Fan control changes real hardware behaviour. MacFan Pro restores automatic fan control when it quits and its watchdog returns control after 15 seconds if the app disappears. Even so, use manual speeds and aggressive rules at your own risk. The software is provided under the MIT license without warranty.

## 🖥️ Compatibility

| | |
|---|---|
| **Tested on** | Mac mini (2024), Apple M4, 10-core CPU, 10-core GPU, 16 GB RAM, macOS 27.0.1 |
| **Minimum OS** | macOS 14 Sonoma |
| **Architecture** | Apple Silicon (arm64) |
| **Fan control** | Mac mini single-fan path (`F0Md` / `F0Tg`). The helper is written for multiple fans, but the UI currently exposes the primary fan. |
| **Sensors** | Curated maps for M1–M4 with automatic discovery fallback. Generic Sensor Mode exposes all SMC temperature keys. |

> **Intel Macs:** the app targets Apple Silicon. The Intel-only CPU throttle fix setting is present for UI parity but disabled.

## 🔨 Build from source

**Requirements:** macOS 14+, Apple Silicon, Command Line Tools (`xcode-select --install`). Full Xcode is optional.

```bash
git clone https://github.com/4eu3/macfan-pro.git
cd macfan-pro
./build.sh
open Build/MacFanPro.app
```

`build.sh`:

- compiles the C AppleSMC bridge with `clang`;
- builds the SwiftUI app and the privileged helper;
- assembles and ad-hoc signs `Build/MacFanPro.app`;
- automatically falls back to a patched SDK copy if the installed Swift compiler and SDK versions do not match.

To rebuild the shippable release archive and checksum:

```bash
./scripts/package-release.sh
```

## 🧱 Architecture

```text
┌─────────────────────────────┐        Unix socket        ┌────────────────────────────┐
│ MacFan Pro.app              │  JSON commands / replies  │ com.macfanpro.helper       │
│ SwiftUI UI · AppModel       │ ◀───────────────────────▶ │ root launch daemon          │
│ sensor polling · rules      │                           │ writes F0Md / F0Tg          │
└──────────────┬──────────────┘                           └──────────────┬─────────────┘
               │                                                         │
               ▼                                                         ▼
      ┌─────────────────┐                                       ┌──────────────────┐
      │ CSMC C library  │                                       │ AppleSMC (IOKit) │
      │ read / write    │                                       │ temperature keys │
      └─────────────────┘                                       └──────────────────┘
```

```text
Sources/
  CSMC/                 C AppleSMC client
  MacFanPro/
    Models/             sensors, settings, fan rules, helper client, logging, notifications
    Views/              main window, menu bar popover, seven settings tabs
    AppDelegate.swift   app lifecycle, windows, menu
    StatusItemController.swift
    HotKeyManager.swift
  MacFanProHelper/      privileged daemon
Resources/              Info.plist, icon, helper scripts
scripts/                icon/banner generation, release packaging
docs/                   screenshots
```

Key SMC mappings live in `SensorCatalog.swift`. Fan writes deliberately poll for the asynchronous SMC response observed on M4 minis instead of reporting a false failure.

## 🗺️ Roadmap

- [ ] Developer ID signing + notarization for a frictionless first launch
- [ ] Multi-fan UI and per-fan curves
- [ ] SMART disk temperature probing
- [ ] Russian and German localization
- [ ] Sparkle-based update feed
- [ ] More Apple Silicon generations in the curated sensor map

## 🩺 Troubleshooting

<details>
<summary><b>Temperature values briefly show 1 °C</b></summary>

Some Apple Silicon sensors can momentarily return `1.0`. MacFan Pro rejects values below 5 °C and above 120 °C, keeps the last valid value and excludes impossible CPU/GPU values from the summary metrics.
</details>

<details>
<summary><b>The popover says “Fan control is read-only”</b></summary>

The helper is missing or not running. Try **Settings → Fan → Install Fan Helper…** and check:

```bash
ls -l /var/run/com.macfanpro.helper.sock
sudo launchctl print system/com.macfanpro.helper
tail -50 /var/log/macfanpro-helper.log
```
</details>

<details>
<summary><b>“Launch at login” does not stick</b></summary>

Move the app to `/Applications`, then toggle the option again. `SMAppService` ties the login item to the app’s location.
</details>

More details: [README.ru.md](README.ru.md) · [open an issue](https://github.com/4eu3/macfan-pro/issues).

## 🤝 Contributing

Issues and pull requests are welcome. For sensor maps, include your `hw.model`, chip name and the SMC keys you tested. Please keep the helper minimal and review anything that touches SMC writes carefully.

## 📜 License & credits

MIT — see [LICENSE](LICENSE).

MacFan Pro is an independent project, **not affiliated with Tunabelly Software or TG Pro**. TG Pro inspired the feature set and the general layout; no TG Pro code or assets are used. Thanks to the open-source macOS community for AppleSMC documentation, including the [smctl M4 mini field notes](https://github.com/leaperone/smctl/blob/main/docs/field-notes-m4-mini.md) that informed async SMC write handling.

<p align="center">
  <sub>Built with SwiftUI, AppKit, IOKit and a healthy respect for fan noise.</sub><br>
  <sub>If MacFan Pro saves your ears, consider giving the repo a ⭐.</sub>
</p>

# Changelog

All notable changes to MacFan Pro are documented here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and this project adheres to [Semantic Versioning](https://semver.org/).

## [1.0.0] — 2026-12-04

### Added

- Native SwiftUI/AppKit menu-bar application for Apple Silicon Macs.
- AppleSMC temperature monitoring with curated CPU/GPU maps and generic discovery fallback.
- Menu bar dashboard with CPU/GPU temperatures and live fan RPM.
- Main sensor window with category filters, historical maximum markers and diagnostics.
- Privileged fan helper with System, Max and Auto Max modes.
- Multi-rule Auto Max editor, gradual ramping and Auto Boost mode.
- Safety watchdog: returns fans to system control 15 seconds after the app disappears.
- Sleep handling and automatic restoration of system fan control on quit.
- Seven settings tabs: Application, Menu Bar, Temperatures, Notifications, Log, Fan, Update.
- Global hotkeys, launch at login, °C/°F, notification thresholds, SMTP test e-mail and CSV logging.
- Filtering of transient implausible SMC values (for example, a brief 1 °C GPU reading).
- Ad-hoc signed Apple Silicon app bundle and reproducible build/release scripts.

### Known limitations

- The release is not notarized by Apple; first launch may require Right-click → Open.
- The UI exposes the primary fan only. The helper protocol supports multiple fans.
- SMART probing is not implemented; SSD temperatures come from SMC.
- The Update tab is informational until an update feed is added.

[1.0.0]: https://github.com/4eu3/macfan-pro/releases/tag/v1.0.0

# Contributing to MacFan Pro

Thanks for helping make Mac fan control better.

## Ways to contribute

- 🐛 Report bugs with macOS version, `hw.model`, chip name and reproduction steps.
- 🌡️ Submit verified SMC key maps for other Apple Silicon Macs.
- 🌍 Improve localization and documentation.
- 🧪 Test fan control on additional Macs — **only if you understand the thermal risk**.
- 🎨 Polish the UI without changing expected macOS behaviour.

## Development setup

1. Install Command Line Tools: `xcode-select --install`.
2. Clone the repository.
3. Build and run:

```bash
./build.sh
open Build/MacFanPro.app
```

To exercise fan control you need to install the helper through **Settings → Fan**. Fan writes touch hardware; do not test aggressive speeds unattended.

## Pull requests

- Keep changes focused and explain the motivation.
- Build the app and verify at least the sensor dashboard and settings window.
- For SMC key changes, include before/after readings and identify the machine.
- Do not commit build products (`Build/`, `dist/`) or credentials.
- By contributing you agree that your work is licensed under the repository's MIT license.

## Sensor reports

Include:

- Mac model identifier (`sysctl hw.model`);
- chip and core counts;
- macOS version;
- the sensor labels and SMC keys you verified;
- screenshots or a short description of how you validated the mapping.

## Code of conduct

Be respectful, assume good intent and keep discussions technical. Harassment or abusive behaviour is not welcome.

# Security policy

## Supported versions

| Version | Supported |
|---|---|
| 1.0.x | ✅ |
| < 1.0 | ❌ |

## Reporting a vulnerability

Please **do not open a public issue** for security problems.

Use GitHub's private vulnerability reporting: open the repository **Security** tab and choose **Report a vulnerability**. Include:

- affected version and macOS version;
- a description of the impact;
- minimal reproduction steps;
- relevant logs, with secrets removed.

You can expect an initial response within 7 days. Confirmed issues will be fixed in a patch release and credited unless you prefer to stay anonymous.

## Privileged helper scope

MacFan Pro installs a small root launch daemon to write SMC fan keys. The helper:

- exposes only a local Unix socket at `/var/run/com.macfanpro.helper.sock`;
- checks the peer UID and only accepts the current console user;
- accepts a fixed command set (`ping`, `heartbeat`, `status`, `setFan`, `setAuto`, `setMax`, `restoreAuto`);
- clamps fan targets to the hardware minimum/maximum;
- restores automatic control after 15 seconds without heartbeat.

Do not install the helper from untrusted builds. The included installer copies the helper to `/Library/PrivilegedHelperTools` and creates a launch daemon; review `Resources/install-helper.sh` before running it.

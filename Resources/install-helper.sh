#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
HELPER_SRC="$SCRIPT_DIR/MacFanProHelper"
HELPER_DST="/Library/PrivilegedHelperTools/com.macfanpro.helper"
PLIST="/Library/LaunchDaemons/com.macfanpro.helper.plist"
LABEL="com.macfanpro.helper"
SOCKET="/var/run/com.macfanpro.helper.sock"

if [ ! -f "$HELPER_SRC" ]; then
  echo "The bundled helper executable was not found at $HELPER_SRC" >&2
  exit 1
fi

mkdir -p /Library/PrivilegedHelperTools
launchctl bootout "system/$LABEL" >/dev/null 2>&1 || true
rm -f "$SOCKET"

cp "$HELPER_SRC" "$HELPER_DST"
chown root:wheel "$HELPER_DST"
chmod 755 "$HELPER_DST"
xattr -dr com.apple.quarantine "$HELPER_DST" >/dev/null 2>&1 || true

cat > "$PLIST" <<'PLIST_EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.macfanpro.helper</string>
    <key>ProgramArguments</key>
    <array>
        <string>/Library/PrivilegedHelperTools/com.macfanpro.helper</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>ProcessType</key>
    <string>Interactive</string>
    <key>ThrottleInterval</key>
    <integer>5</integer>
    <key>StandardOutPath</key>
    <string>/var/log/macfanpro-helper.log</string>
    <key>StandardErrorPath</key>
    <string>/var/log/macfanpro-helper.log</string>
</dict>
</plist>
PLIST_EOF

chown root:wheel "$PLIST"
chmod 644 "$PLIST"
launchctl enable "system/$LABEL" >/dev/null 2>&1 || true
launchctl bootstrap system "$PLIST"
launchctl kickstart -k "system/$LABEL" >/dev/null 2>&1 || true

for _ in $(seq 1 30); do
  if [ -S "$SOCKET" ]; then
    exit 0
  fi
  sleep 0.2
done

echo "The fan helper was installed but did not start. See /var/log/macfanpro-helper.log" >&2
exit 1

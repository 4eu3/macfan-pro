#!/bin/bash
set -euo pipefail
HELPER_DST="/Library/PrivilegedHelperTools/com.macfanpro.helper"
PLIST="/Library/LaunchDaemons/com.macfanpro.helper.plist"
LABEL="com.macfanpro.helper"
SOCKET="/var/run/com.macfanpro.helper.sock"

launchctl bootout "system/$LABEL" >/dev/null 2>&1 || true
rm -f "$PLIST" "$HELPER_DST" "$SOCKET"
echo "MacFanPro fan helper removed."

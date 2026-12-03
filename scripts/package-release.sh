#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' Resources/Info.plist)"
APP="$ROOT/Build/MacFanPro.app"
DIST="$ROOT/dist"
ZIP_NAME="MacFanPro-${VERSION}.zip"

./build.sh

rm -rf "$DIST"
mkdir -p "$DIST"

# --norsrc avoids the __MACOSX metadata directory in the archive.
ditto -c -k --norsrc --keepParent "$APP" "$DIST/$ZIP_NAME"
( cd "$DIST" && shasum -a 256 "$ZIP_NAME" > SHA256SUMS.txt )

echo
echo "Release artifacts:"
ls -lh "$DIST"
echo
echo "Version: $VERSION ($BUILD)"
cat "$DIST/SHA256SUMS.txt"

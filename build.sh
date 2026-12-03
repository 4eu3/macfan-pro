#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

BUILD="$ROOT/Build"
CACHE="$ROOT/.build-cache"
mkdir -p "$BUILD" "$CACHE/tmp" "$CACHE/clang"
export TMPDIR="$CACHE/tmp"
export CLANG_MODULE_CACHE_PATH="$CACHE/clang"
export SWIFTPM_MODULECACHE_OVERRIDE="$CACHE/clang"

SDK="$(xcrun --show-sdk-path)"
TARGET="arm64-apple-macos14.0"

check_sdk() {
  printf 'import Foundation\nprint("ok")\n' > "$CACHE/sdkcheck.swift"
  swiftc -sdk "$1" -module-cache-path "$CACHE/clang" -target "$TARGET" "$CACHE/sdkcheck.swift" -o "$CACHE/sdkcheck" >/dev/null 2>&1
}

if ! check_sdk "$SDK"; then
  echo "==> The installed Swift compiler does not match the SDK. Using a patched SDK copy."
  PATCHED="$ROOT/.build-sdk"
  if [ ! -f "$PATCHED/usr/lib/swift/Swift.swiftmodule/arm64e-apple-macos.swiftinterface" ]; then
    rm -rf "$PATCHED"
    if ! cp -cR "$SDK" "$PATCHED" 2>/dev/null; then
      cp -R "$SDK" "$PATCHED"
    fi
    chmod -R u+w "$PATCHED/usr/lib/swift"
  fi
  BUILDVER="$(swiftc -version 2>&1 | grep -o 'swiftlang-[0-9.]*' | head -1 | sed 's/swiftlang-//')"
  sed -i '' -E "s/swiftlang-[0-9.]+/swiftlang-${BUILDVER}/g" "$PATCHED/usr/lib/swift/Swift.swiftmodule/arm64e-apple-macos.swiftinterface"
  SDK="$PATCHED"
  if ! check_sdk "$SDK"; then
    echo "error: Unable to prepare a compatible SDK. Install Xcode or a matching Command Line Tools package." >&2
    exit 1
  fi
fi

echo "==> Compiling SMC library"
clang -O2 -target "$TARGET" -isysroot "$SDK" -I Sources/CSMC/include -c Sources/CSMC/smc.c -o "$BUILD/smc.o"

SWIFT_FILES=($(find Sources/MacFanPro -name '*.swift' | sort))
echo "==> Compiling MacFan Pro (${#SWIFT_FILES[@]} Swift files)"
swiftc -O \
  -sdk "$SDK" -target "$TARGET" \
  -module-cache-path "$CACHE/clang" \
  -import-objc-header Sources/MacFanPro/Bridging.h \
  -I Sources/CSMC/include \
  "${SWIFT_FILES[@]}" "$BUILD/smc.o" \
  -framework AppKit -framework SwiftUI -framework Combine -framework IOKit \
  -framework Carbon -framework ServiceManagement -framework UserNotifications \
  -framework SystemConfiguration \
  -o "$BUILD/MacFanPro"

echo "==> Compiling privileged helper"
swiftc -O \
  -sdk "$SDK" -target "$TARGET" \
  -module-cache-path "$CACHE/clang" \
  -import-objc-header Sources/MacFanProHelper/Bridging.h \
  -I Sources/CSMC/include \
  Sources/MacFanProHelper/main.swift Sources/MacFanPro/Models/SMC.swift "$BUILD/smc.o" \
  -framework Foundation -framework IOKit -framework SystemConfiguration \
  -o "$BUILD/MacFanProHelper"

echo "==> Building app bundle"
APP="$BUILD/MacFanPro.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Library/Helper"
cp "$BUILD/MacFanPro" "$APP/Contents/MacOS/MacFanPro"
cp "$BUILD/MacFanProHelper" "$APP/Contents/Library/Helper/MacFanProHelper"
cp "$BUILD/MacFanProHelper" "$APP/Contents/Resources/MacFanProHelper"
cp Resources/install-helper.sh "$APP/Contents/Resources/install-helper.sh"
cp Resources/uninstall-helper.sh "$APP/Contents/Resources/uninstall-helper.sh"
chmod +x "$APP/Contents/Resources/install-helper.sh" "$APP/Contents/Resources/uninstall-helper.sh"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp Resources/Info.plist "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"
codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true
echo "==> Built $APP"

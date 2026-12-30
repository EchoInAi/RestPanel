#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
ARCHIVE="${1:?Provide the versioned installation ZIP}"
mkdir -p .build/compatibility-staging
COMPAT_STAGING="$(mktemp -d "$PWD/.build/compatibility-staging/restpanel.XXXXXX")"
trap 'rm -rf "${COMPAT_STAGING:?}"' EXIT
ditto -x -k "$ARCHIVE" "$COMPAT_STAGING"
APP="$COMPAT_STAGING/到点.app"
PLIST="$APP/Contents/Info.plist"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$PLIST")" = app.restpanel.desktop
test "$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$PLIST")" = 13.0
codesign --verify --deep --strict "$APP"
for language in en zh-Hans; do
  test -s "$APP/Contents/Resources/$language.lproj/Localizable.strings"
  plutil -lint "$APP/Contents/Resources/$language.lproj/Localizable.strings"
done
BINARY="$APP/Contents/MacOS/RestPanel"
for architecture in arm64 x86_64; do
  # Xcode 16 expects the input first. Some newer tools accept one architecture per call.
  lipo "$BINARY" -verify_arch "$architecture"
  BUILD_INFO="$(xcrun vtool -arch "$architecture" -show-build "$BINARY")"
  printf '%s\n' "$BUILD_INFO"
  printf '%s\n' "$BUILD_INFO" | awk '/minos/ { found=1; if ($2 != "13.0") exit 1 } END { if (!found) exit 1 }'
done
if otool -L "$BINARY" | grep -Eq '^[[:space:]]+/(Users/|opt/homebrew/|usr/local/)'; then
  echo 'Unexpected dependency on a developer machine library' >&2; exit 1
fi
unzip -t "$ARCHIVE" >/dev/null
echo 'PASS archive, fixed identity, signature, arm64 + x86_64, macOS 13 deployment target and library paths'

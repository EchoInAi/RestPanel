#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

APP_DATE="${APP_DATE:-$(date +%Y-%m-%d)}"
APP_VERSION="${APP_VERSION:-$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' resources/Info.plist)}"
APP_BASENAME="到点-codex-${APP_DATE}-v${APP_VERSION}"
ARCHIVE_PATH="$PWD/dist/${APP_BASENAME}.zip"
if [ -e "$ARCHIVE_PATH" ]; then
  echo "Archive already exists: $ARCHIVE_PATH. Preserve it and increment APP_VERSION before rebuilding." >&2
  exit 1
fi

if [ "${1:-}" = "--universal" ]; then
  mkdir -p .build/universal
  for architecture in arm64 x86_64; do
    bash scripts/swift-local.sh build -c release --arch "$architecture"
    BIN_DIR="$(bash scripts/swift-local.sh build -c release --arch "$architecture" --show-bin-path)"
    cp "$BIN_DIR/RestPanel" ".build/universal/RestPanel-$architecture"
  done
  lipo -create .build/universal/RestPanel-arm64 .build/universal/RestPanel-x86_64 -output .build/universal/RestPanel
  EXECUTABLE="$PWD/.build/universal/RestPanel"
else
  bash scripts/swift-local.sh build -c release
  BIN_DIR="$(bash scripts/swift-local.sh build -c release --show-bin-path)"
  EXECUTABLE="$BIN_DIR/RestPanel"
fi

mkdir -p .build/app-staging
STAGING_DIR="$(mktemp -d "$PWD/.build/app-staging/restpanel.XXXXXX")"
trap 'rm -rf "${STAGING_DIR:?}"' EXIT
STAGING="$STAGING_DIR/到点.app"
mkdir -p "$STAGING/Contents/MacOS" "$STAGING/Contents/Resources" dist
cp "$EXECUTABLE" "$STAGING/Contents/MacOS/RestPanel"
cp resources/Info.plist "$STAGING/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${APP_VERSION}" "$STAGING/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${APP_VERSION}" "$STAGING/Contents/Info.plist"

export CLANG_MODULE_CACHE_PATH="$PWD/.build/module-cache"
swiftc Sources/RestPanel/ClosedEyesMark.swift scripts/make-icon.swift -o .build/make-icon
.build/make-icon "$PWD/.build/AppIcon.iconset"
cp "$PWD/.build/AppIcon.icns" "$STAGING/Contents/Resources/AppIcon.icns"
cp resources/Assets.car "$STAGING/Contents/Resources/Assets.car"
cp -R resources/en.lproj resources/zh-Hans.lproj "$STAGING/Contents/Resources/"

if [ -n "${SIGN_IDENTITY:-}" ]; then
  codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$STAGING"
else
  codesign --force --sign - "$STAGING"
fi
codesign --verify --deep --strict "$STAGING"
ditto -c -k --sequesterRsrc --keepParent "$STAGING" "$ARCHIVE_PATH"
# Keep only the versioned archive. Installation always targets the one stable app.
echo "Archive: $PWD/dist/${APP_BASENAME}.zip"
echo "Install: bash scripts/install-app.sh '$ARCHIVE_PATH'"

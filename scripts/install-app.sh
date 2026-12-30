#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
CHECK_ONLY=false
if [ "${1:-}" = "--check" ]; then CHECK_ONLY=true; shift; fi
ARCHIVE="${1:?Usage: bash scripts/install-app.sh [--check] dist/到点-codex-DATE-vVERSION.zip}"
[ -f "$ARCHIVE" ] || { echo "Archive not found: $ARCHIVE" >&2; exit 1; }
# Reject archive traversal before extraction.
unzip -Z1 "$ARCHIVE" | LC_ALL=C awk '/^\// || /(^|\/)\.\.(\/|$)/ { bad=1 } END { exit bad }'
mkdir -p .build/install-staging
INSTALL_STAGING="$(mktemp -d "$PWD/.build/install-staging/restpanel.XXXXXX")"
trap 'rm -rf "${INSTALL_STAGING:?}"' EXIT
ditto -x -k "$ARCHIVE" "$INSTALL_STAGING"
APP="$INSTALL_STAGING/到点.app"
[ -d "$APP" ] || { echo "ZIP must contain 到点.app" >&2; exit 1; }
APP_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
[ "$APP_ID" = "app.restpanel.desktop" ] || { echo "Bundle ID mismatch" >&2; exit 1; }
codesign --verify --deep --strict "$APP"
lipo -verify_arch "$(uname -m)" "$APP/Contents/MacOS/RestPanel"
export CLANG_MODULE_CACHE_PATH="$PWD/.build/module-cache"
swiftc scripts/replace-app.swift -o .build/replace-app
if $CHECK_ONLY; then .build/replace-app --check "$APP"; exit; fi
.build/replace-app --check "$APP"
for OLD_APP in /Applications/到点.app /Applications/RestPanel.app; do
if [ -d "$OLD_APP" ]; then
  OLD_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$OLD_APP/Contents/Info.plist")"
  [[ "$OLD_VERSION" =~ ^[0-9]+(\.[0-9]+)*$ ]] || { echo "Invalid installed version" >&2; exit 1; }
  OLD_NAME="$(basename "$OLD_APP" .app)"
  BACKUP="$PWD/dist/${OLD_NAME}安装前备份-codex-${APP_DATE:-$(date +%Y-%m-%d)}-v${OLD_VERSION}.zip"
  [ ! -e "$BACKUP" ] || { echo "Backup exists; preserve it and inspect before retrying: $BACKUP" >&2; exit 1; }
  ditto -c -k --sequesterRsrc --keepParent "$OLD_APP" "$BACKUP"
  unzip -t "$BACKUP" >/dev/null
fi
done
.build/replace-app "$APP"
codesign --verify --deep --strict /Applications/到点.app

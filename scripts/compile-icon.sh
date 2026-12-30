#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/module-cache
export CLANG_MODULE_CACHE_PATH="$PWD/.build/module-cache"
swiftc Sources/RestPanel/ClosedEyesMark.swift scripts/make-icon.swift -o .build/make-icon
.build/make-icon "$PWD/.build/AppIcon.iconset" "$PWD/resources"
ICON_STAGE="$(mktemp -d "${TMPDIR:-/tmp}/restpanel-icon.XXXXXX")"
trap 'rm -rf "${ICON_STAGE:?}"' EXIT
cp -R resources/AppIcon.icon "$ICON_STAGE/AppIcon.icon"
mkdir "$ICON_STAGE/output"
xcrun actool "$ICON_STAGE/AppIcon.icon" --compile "$ICON_STAGE/output" \
  --app-icon AppIcon --include-all-app-icons --platform macosx --target-device mac \
  --minimum-deployment-target 13.0 --bundle-identifier app.restpanel.desktop \
  --output-partial-info-plist "$ICON_STAGE/icon-info.plist" --output-format human-readable-text --warnings --errors
test -s "$ICON_STAGE/output/Assets.car"
cp "$ICON_STAGE/output/Assets.car" resources/Assets.car
echo 'Updated SVG and modern icon asset from ClosedEyesGeometry. ICNS is generated at build time.'

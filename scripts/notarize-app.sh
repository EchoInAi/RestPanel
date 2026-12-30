#!/bin/bash
# Prepare a new notarized ZIP from an already Developer-ID-signed ZIP.
set -euo pipefail
cd "$(dirname "$0")/.."
ARCHIVE="${1:?Usage: NOTARY_PROFILE=profile bash scripts/notarize-app.sh signed.zip}"
test -f "$ARCHIVE"
mkdir -p .build/notary-staging
NOTARY_STAGE="$(mktemp -d "$PWD/.build/notary-staging/restpanel.XXXXXX")"
trap 'rm -rf "${NOTARY_STAGE:?}"' EXIT
unzip -Z1 "$ARCHIVE" | LC_ALL=C awk '/^\// || /(^|\/)\.\.(\/|$)/ { bad=1 } END { exit bad }'
ditto -x -k "$ARCHIVE" "$NOTARY_STAGE"
APP="$NOTARY_STAGE/到点.app"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")" = app.restpanel.desktop
codesign --verify --deep --strict "$APP"
SIGNATURE="$(codesign -dv --verbose=4 "$APP" 2>&1)"
printf '%s\n' "$SIGNATURE" | grep -Eq '^Authority=Developer ID Application:' || {
  echo 'Developer ID Application signature required. This local preview cannot be notarized.' >&2; exit 2;
}
printf '%s\n' "$SIGNATURE" | grep -Eq 'flags=.*runtime' || { echo 'Hardened runtime is required.' >&2; exit 2; }
NOTARY_PROFILE="${NOTARY_PROFILE:?Set a notarytool Keychain profile; do not put credentials in this script.}"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")"
[[ "$VERSION" =~ ^[0-9]+(\.[0-9]+)*$ ]]
OUTPUT="$PWD/dist/到点已公证-codex-${APP_DATE:-$(date +%Y-%m-%d)}-v${VERSION}.zip"
test ! -e "$OUTPUT" || { echo "Preserve existing archive: $OUTPUT" >&2; exit 1; }
xcrun notarytool submit "$ARCHIVE" --keychain-profile "$NOTARY_PROFILE" --wait --output-format json > "$NOTARY_STAGE/result.json"
python3 -c 'import json,sys; r=json.load(open(sys.argv[1])); print("Notarization:",r.get("status")); sys.exit(0 if r.get("status")=="Accepted" else 1)' "$NOTARY_STAGE/result.json"
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"
codesign --verify --deep --strict "$APP"
spctl --assess --type execute --verbose=2 "$APP"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$OUTPUT"
unzip -t "$OUTPUT" >/dev/null
shasum -a 256 "$OUTPUT"
echo "Notarized archive: $OUTPUT"

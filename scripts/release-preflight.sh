#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
ARCHIVE="${1:?Usage: bash scripts/release-preflight.sh installation.zip}"
python3 scripts/check-localization.py
bash scripts/check-compatibility.sh "$ARCHIVE"
mkdir -p .build/release-staging
RELEASE_STAGE="$(mktemp -d "$PWD/.build/release-staging/restpanel.XXXXXX")"
trap 'rm -rf "${RELEASE_STAGE:?}"' EXIT
ditto -x -k "$ARCHIVE" "$RELEASE_STAGE"
APP="$RELEASE_STAGE/到点.app"
SIGNATURE="$(codesign -dv --verbose=4 "$APP" 2>&1)"
if ! printf '%s\n' "$SIGNATURE" | grep -Eq '^Authority=Developer ID Application:'; then
  echo 'LOCAL PREVIEW ONLY: Developer ID Application signing and notarization are still required.' >&2
  exit 2
fi
xcrun stapler validate "$APP"
spctl --assess --type execute --verbose=2 "$APP"
shasum -a 256 "$ARCHIVE"
echo 'PASS package/signing/notarization checks. Physical-device and desktop-interaction acceptance is separate.'

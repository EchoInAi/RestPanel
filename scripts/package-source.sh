#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
APP_DATE="${APP_DATE:-$(date +%Y-%m-%d)}"
APP_VERSION="${APP_VERSION:-$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' resources/Info.plist)}"
ARCHIVE="$PWD/dist/到点源码-codex-${APP_DATE}-v${APP_VERSION}.zip"
SOURCE_PATHS=(Package.swift Sources Tests scripts resources .github .gitignore README.md CHANGELOG.md LICENSE CONTRIBUTING.md docs)
case "${1:-}" in
  --public) ARCHIVE="$PWD/dist/${APP_DATE}_到点_公开源码_v${APP_VERSION}.zip" ;;
  "") if [ -d design ]; then SOURCE_PATHS+=(design); fi ;;
  *) echo "Usage: bash scripts/package-source.sh [--public]" >&2; exit 1 ;;
esac
if [ -e "$ARCHIVE" ]; then echo "Archive exists; increment APP_VERSION." >&2; exit 1; fi
mkdir -p dist
if [ "${1:-}" = "--public" ]; then
  # Only export a reviewed commit from this project, never a parent repository.
  if [ "$(git rev-parse --show-toplevel 2>/dev/null)" != "$PWD" ] ||
     ! git rev-parse --verify HEAD >/dev/null 2>&1 ||
     [ -n "$(git status --porcelain --untracked-files=normal)" ]; then
    echo "Public export requires a clean, committed RestPanel repository." >&2
    exit 1
  fi
  git archive --format=zip --output="$ARCHIVE" HEAD
else
  # Local backups may include design drafts and historical documentation.
  zip -qr "$ARCHIVE" "${SOURCE_PATHS[@]}" -x '*/.DS_Store' '*/._*'
fi
echo "$ARCHIVE"

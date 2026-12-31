#!/usr/bin/env bash
# The 1024x1024 app icon is stored in the repository as base64 text
# (AppIcon1024.png.base64) because it was published through a text-only API.
# This script decodes it back to AppIcon1024.png. Safe to run repeatedly.
set -euo pipefail
cd "$(dirname "$0")/.."

ICON_DIR="OpenCode/Assets.xcassets/AppIcon.appiconset"
SRC="$ICON_DIR/AppIcon1024.png.base64"
OUT="$ICON_DIR/AppIcon1024.png"

if [ ! -f "$SRC" ]; then
  echo "Missing $SRC" >&2
  exit 1
fi

if [ -f "$OUT" ] && cmp -s <(base64 --decode "$SRC" 2>/dev/null || base64 -D -i "$SRC" 2>/dev/null) "$OUT"; then
  echo "App icon already restored at $OUT"
  exit 0
fi

# GNU coreutils (Linux): base64 --decode
# BSD / macOS: base64 -D -i <in> -o <out>
if base64 --decode "$SRC" > "$OUT.tmp" 2>/dev/null && [ -s "$OUT.tmp" ]; then
  :
elif base64 -D -i "$SRC" -o "$OUT.tmp" 2>/dev/null && [ -s "$OUT.tmp" ]; then
  :
else
  echo "Could not decode $SRC with base64" >&2
  rm -f "$OUT.tmp"
  exit 1
fi

mv "$OUT.tmp" "$OUT"
echo "Restored $OUT"

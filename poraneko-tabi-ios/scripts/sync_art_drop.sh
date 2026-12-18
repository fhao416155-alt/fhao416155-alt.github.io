#!/bin/sh
# Copy a replacement artist drop into the app resources.
# Usage: scripts/sync_art_drop.sh /path/to/assets
set -eu
SRC="${1:-ArtDrop/assets}"
ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
if [ ! -d "$SRC" ]; then
  echo "No art drop at $SRC"
  exit 1
fi
if [ -f "$SRC/themes/themes.json" ]; then
  cp "$SRC/themes/themes.json" "$ROOT/Shared/Resources/themes.json"
  echo "Updated themes.json. Built-in Swift tokens still fill any missing theme id."
fi
if [ -f "$SRC/map/japan_47_prefectures.svg" ]; then
  cp "$SRC/map/japan_47_prefectures.svg" "$ROOT/PoranekoTabi/Resources/japan_47_prefectures.svg"
fi
if [ -f "$SRC/frames/frames_spec.json" ]; then
  cp "$SRC/frames/frames_spec.json" "$ROOT/PoranekoTabi/Resources/frames_spec.json"
fi
echo "Art drop synced. Replace PNGs in Assets.xcassets imagesets when the rasters change."

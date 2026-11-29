#!/bin/bash
# Assembles Paddock's web page into dist/site/ (or the folder given): site/index.html with the pictures the
# README uses, and the app icon. .github/workflows/pages.yml publishes the result.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${1:-$ROOT/dist/site}"

rm -rf "$OUT"
mkdir -p "$OUT/images"
cp "$ROOT/site/index.html" "$OUT/index.html"
cp "$ROOT/site/social-preview.png" "$OUT/social-preview.png"
cp "$ROOT/Resources/AppIcon.svg" "$OUT/icon.svg"
for picture in main-window-light main-window-dark mail-text-light logs-light dumps-light \
               main-services-light main-tasks-light main-devices-light \
               mail-text-dark logs-dark dumps-dark main-services-dark main-tasks-dark main-devices-dark; do
  cp "$ROOT/docs/images/$picture.png" "$OUT/images/$picture.png"
done
# No Jekyll: the files are served as they are.
touch "$OUT/.nojekyll"
echo "The page is in $OUT."

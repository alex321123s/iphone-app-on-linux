#!/bin/bash
# Render svg/*.svg to png/*.png with throwaway headless Chrome (390x844), then a 30 fps mp4 + contact sheet.
cd "$(dirname "$0")"
P=$(mktemp -d); mkdir -p png
for s in svg/*.svg; do
  b=$(basename "$s" .svg)
  google-chrome --headless=new --disable-gpu --no-sandbox --user-data-dir="$P" --hide-scrollbars \
    --window-size=390,844 --screenshot="$PWD/png/$b.png" "file://$PWD/$s" >/dev/null 2>&1
done
rm -rf "$P"

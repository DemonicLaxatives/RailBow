#!/usr/bin/env bash
# Not a test: lays the same tracks (parallel, crossings, a branch; trains both
# ways and one way) with each mode of the preset (where sides meet: nearest,
# left, right), headless, and draws the tiles side by side in
# tests/look-output/methods.png (layouts down, modes across), with the text maps
# next to it (methods-<layout>-<mode>.txt).
# Usage: tests/methods.sh [out folder]   (FACTORIO= as for run.sh)
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$REPO/tests/look-output}"
FACTORIO="${FACTORIO:-$HOME/Games/factorio/bin/x64/factorio}"
READ_DATA="$(cd "$(dirname "$FACTORIO")/../../data" && pwd)"
WORKDIR="${WORKDIR:-$(mktemp -d)}"
mkdir -p "$WORKDIR/mods" "$WORKDIR/write" "$OUT"
ln -sfn "$REPO" "$WORKDIR/mods/RailBow"
ln -sfn "$REPO/tests/railbow-test" "$WORKDIR/mods/railbow-test"
mods='{"name":"base","enabled":true},{"name":"RailBow","enabled":true},{"name":"railbow-test","enabled":true}'
for m in elevated-rails quality space-age; do mods+=",{\"name\":\"$m\",\"enabled\":false}"; done
echo "{\"mods\":[$mods]}" > "$WORKDIR/mods/mod-list.json"
printf '[path]\nread-data=%s\nwrite-data=%s\n' "$READ_DATA" "$WORKDIR/write" > "$WORKDIR/config.ini"
"$FACTORIO" -c "$WORKDIR/config.ini" --mod-directory "$WORKDIR/mods" \
  --test-scenario railbow-test/methods --test-ticks 600 > "$WORKDIR/stdout.log" 2>&1 || true
MAPS="$WORKDIR/write/script-output"
if [[ ! -e "$MAPS/look-done" ]]; then
  echo "no maps (log: $WORKDIR/stdout.log)"; grep -E "Error|LOOK" "$WORKDIR/stdout.log" | tail -8; exit 1
fi
grep "LOOK .*only" "$WORKDIR/stdout.log" || true
cp "$MAPS"/methods-*.txt "$OUT"/
python3 "$REPO/tests/draw_maps.py" "$OUT" "$OUT/methods.png"
echo "$OUT/methods.png"

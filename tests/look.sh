#!/usr/bin/env bash
# Opens RailBow's windows in the game (a throwaway config and mod folder, as for
# run.sh) and saves a screenshot of them, then closes the game: to look at the GUI.
# The game's window shows for a few seconds.
# Usage: tests/look.sh [out.png]   (default: look.png in the run's folder)
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
FACTORIO="${FACTORIO:-$HOME/Games/factorio/bin/x64/factorio}"
READ_DATA="$(cd "$(dirname "$FACTORIO")/../../data" && pwd)"
WORKDIR="${WORKDIR:-$(mktemp -d)}"
OUT="${1:-$WORKDIR/look.png}"
mkdir -p "$WORKDIR/mods" "$WORKDIR/write"
ln -sfn "$REPO" "$WORKDIR/mods/RailBow"
ln -sfn "$REPO/tests/railbow-test" "$WORKDIR/mods/railbow-test"
mods='{"name":"base","enabled":true},{"name":"RailBow","enabled":true},{"name":"railbow-test","enabled":true}'
for m in elevated-rails quality space-age; do mods+=",{\"name\":\"$m\",\"enabled\":false}"; done
echo "{\"mods\":[$mods]}" > "$WORKDIR/mods/mod-list.json"
cat > "$WORKDIR/config.ini" <<CFG
[path]
read-data=$READ_DATA
write-data=$WORKDIR/write
CFG
SHOT="$WORKDIR/write/script-output/railbow-look.png"
rm -f "$SHOT"
"$FACTORIO" -c "$WORKDIR/config.ini" --mod-directory "$WORKDIR/mods" \
  --load-scenario railbow-test/look --disable-audio > "$WORKDIR/stdout.log" 2>&1 &
pid=$!
for _ in $(seq 1 120); do
  [[ -s "$SHOT" ]] && break
  kill -0 "$pid" 2>/dev/null || break
  sleep 0.5
done
sleep 1
kill "$pid" 2>/dev/null || true
wait "$pid" 2>/dev/null || true
if [[ -s "$SHOT" ]]; then
  cp "$SHOT" "$OUT"
  echo "$OUT"
else
  echo "no screenshot (log: $WORKDIR/stdout.log)"; tail -5 "$WORKDIR/stdout.log"; exit 1
fi

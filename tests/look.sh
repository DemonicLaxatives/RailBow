#!/usr/bin/env bash
# Not a test: runs a "look" scenario of the test mod in the game (a throwaway
# config and mod folder, as for run.sh) and collects its screenshots, then closes
# the game. The game needs a window (screenshots need graphics, which the
# headless test runs don't have): it opens windowed, and minimised as soon as it
# shows if xdotool is installed (the game is put on XWayland for it).
#   look     RailBow's windows, with a few presets
# (For the modes, tests/methods.sh draws them without the game's window.)
# A scenario writes script-output/look-done when its screenshots are taken.
# Usage: tests/look.sh [scenario] [out folder]   (default: look, tests/look-output)
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
SCENARIO="${1:-look}"
OUT="${2:-$REPO/tests/look-output}"
FACTORIO="${FACTORIO:-$HOME/Games/factorio/bin/x64/factorio}"
READ_DATA="$(cd "$(dirname "$FACTORIO")/../../data" && pwd)"
WORKDIR="${WORKDIR:-$(mktemp -d)}"
mkdir -p "$WORKDIR/mods" "$WORKDIR/write" "$OUT"
ln -sfn "$REPO" "$WORKDIR/mods/RailBow"
ln -sfn "$REPO/tests/railbow-test" "$WORKDIR/mods/railbow-test"
mods='{"name":"base","enabled":true},{"name":"RailBow","enabled":true},{"name":"railbow-test","enabled":true}'
for m in elevated-rails quality space-age; do mods+=",{\"name\":\"$m\",\"enabled\":false}"; done
echo "{\"mods\":[$mods]}" > "$WORKDIR/mods/mod-list.json"
cat > "$WORKDIR/config.ini" <<CFG
[path]
read-data=$READ_DATA
write-data=$WORKDIR/write
[graphics]
full-screen=false
halt-rendering-when-minimized=false
[interface]
ui-scale-mode=manual-pixels
custom-ui-scale=1.25
CFG
SHOTS="$WORKDIR/write/script-output"
rm -rf "$SHOTS"
command -v xdotool >/dev/null && export SDL_VIDEODRIVER=x11
"$FACTORIO" -c "$WORKDIR/config.ini" --mod-directory "$WORKDIR/mods" \
  --load-scenario "railbow-test/$SCENARIO" --disable-audio > "$WORKDIR/stdout.log" 2>&1 &
pid=$!
if command -v xdotool >/dev/null; then
  # (the game shows its window again while it starts: minimised for a few seconds)
  (w=$(timeout 60 xdotool search --sync --onlyvisible --pid "$pid" 2>/dev/null | head -1) &&
    for _ in $(seq 1 10); do xdotool windowminimize "$w" 2>/dev/null; sleep 0.5; done || true) &
fi
# (at most LOOK_TIMEOUT seconds, default 300)
for _ in $(seq 1 $(( ${LOOK_TIMEOUT:-300} * 2 ))); do
  [[ -e "$SHOTS/look-done" || -e "$SHOTS/look-error" ]] && break
  kill -0 "$pid" 2>/dev/null || break
  # (a Lua error, or mods that don't load: the game would wait on its dialog)
  if grep -qE "non-recoverable error|Error while running event|Failed to load mods" "$WORKDIR/stdout.log"; then
    crashed=1; break
  fi
  # (the game stopped if it takes more than LOOK_MAX_GB of memory, default 5)
  rss=$(ps -o rss= -p "$pid" 2>/dev/null || echo 0)
  if (( ${rss:-0} > ${LOOK_MAX_GB:-5} * 1048576 )); then
    echo "the game took more than ${LOOK_MAX_GB:-5} GB of memory: stopped"; break
  fi
  sleep 0.5
done
kill "$pid" 2>/dev/null || true
wait "$pid" 2>/dev/null || true
grep "LOOK " "$WORKDIR/stdout.log" || true
if [[ -n "${crashed:-}" ]]; then
  echo "the game hit an error (closed it; log: $WORKDIR/stdout.log):"
  grep -A24 -E "Exception at tick|Failed to load mods" "$WORKDIR/stdout.log" | head -40; exit 1
fi
if [[ -e "$SHOTS/look-error" ]]; then
  echo "the scenario failed: $(cat "$SHOTS/look-error")"; exit 1
fi
if [[ -e "$SHOTS/look-done" ]]; then
  cp "$SHOTS"/*.png "$OUT"/
  cp "$SHOTS"/*.txt "$OUT"/ 2>/dev/null || true
  ls "$OUT"
else
  echo "no screenshots (log: $WORKDIR/stdout.log)"; grep -iE "error|LOOK" "$WORKDIR/stdout.log" | tail -8; exit 1
fi

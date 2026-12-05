#!/usr/bin/env bash
# Not a test: runs a "look" scenario of the test mod in the game (a throwaway
# config and mod folder, as for run.sh) and collects its screenshots, then closes
# the game. The game needs a window (screenshots need graphics, which the
# headless test runs don't have): it opens windowed, and minimised as soon as it
# shows if xdotool is installed (the game is put on XWayland for it).
#   look     RailBow's windows, with a few presets
#   portal   the recorded portal scenes (tests/railbow-test/scenes; see
#            docs/DEVELOPMENT.md, Portal pictures): one game per UI scale and
#            set of mods among them, the mods taken from your game's mods folder
# (For the modes, tests/methods.sh draws them without the game's window.)
# A scenario writes script-output/look-done when its screenshots are taken.
# Usage: tests/look.sh [scenario] [out folder]   (default: look, tests/look-output;
#   portal: mod-portal/images)
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
SCENARIO="${1:-look}"
OUT="${2:-$REPO/tests/look-output}"
[[ "$SCENARIO" == "portal" && -z "${2:-}" ]] && OUT="$REPO/mod-portal/images"
FACTORIO="${FACTORIO:-$HOME/Games/factorio/bin/x64/factorio}"
READ_DATA="$(cd "$(dirname "$FACTORIO")/../../data" && pwd)"
SCENES="$REPO/tests/railbow-test/scenes"

# The portal scenes: grouped, then this script again for each group, with
# LOOK_SCALE, LOOK_MODS (built-in mods to enable) and LOOK_LINKS (other mods'
# zips or folders), the group's scenes named in scenes/run.lua.
if [[ "$SCENARIO" == "portal" && -z "${LOOK_GROUP:-}" ]]; then
  status=0
  trap 'rm -f "$SCENES/run.lua"' EXIT
  # (| between the fields: tabs would run empty ones together)
  while IFS='|' read -r kind a b c d; do
    if [[ "$kind" == "skip" ]]; then echo "skipped $a: $b"; continue; fi
    printf 'return {%s}\n' "$b" > "$SCENES/run.lua"
    LOOK_GROUP=1 LOOK_SCALE="$a" LOOK_MODS="$c" LOOK_LINKS="$d" "$0" portal "$OUT" || status=1
  done < <(python3 - "$SCENES" "$READ_DATA" "$(dirname "$READ_DATA")/mods" <<'PY'
import json, pathlib, sys
scenes, data, mods = (pathlib.Path(a) for a in sys.argv[1:])
builtin = {p.name for p in data.iterdir() if p.is_dir()} - {"core"}
ours = {"RailBow", "railbow-test"}
groups = {}
for f in sorted(scenes.glob("*.json")):
    meta = json.loads(f.read_text())
    enable, links, missing = [], [], None
    for name, version in sorted(meta["mods"].items()):
        if name in ours or name == "base": continue
        if name in builtin: enable.append(name); continue
        zip_, folder = mods / f"{name}_{version}.zip", mods / name
        if zip_.exists(): links.append(str(zip_))
        elif folder.is_dir() and json.loads((folder / "info.json").read_text()).get("version") == version: links.append(str(folder))
        else: missing = f"{name} {version} not found in {mods}"; break
    if missing: print(f"skip|{f.stem}|{missing}"); continue
    key = (meta["scale"], " ".join(enable), " ".join(links))
    groups.setdefault(key, []).append(f.stem)
for (scale, enable, links), names in groups.items():
    print("group|%s|%s|%s|%s" % (scale, ",".join(f'"{n}"' for n in names), enable, links))
PY
)
  exit $status
fi
WORKDIR="${WORKDIR:-$(mktemp -d)}"
mkdir -p "$WORKDIR/mods" "$WORKDIR/write" "$OUT"
ln -sfn "$REPO" "$WORKDIR/mods/RailBow"
ln -sfn "$REPO/tests/railbow-test" "$WORKDIR/mods/railbow-test"
mods='{"name":"base","enabled":true},{"name":"RailBow","enabled":true},{"name":"railbow-test","enabled":true}'
if [[ -n "${LOOK_GROUP:-}" ]]; then
  # (every built-in mod as the scenes' group has it; the others linked)
  for d in "$READ_DATA"/*/; do
    m="$(basename "$d")"; [[ "$m" == core || "$m" == base ]] && continue
    on=false; [[ " $LOOK_MODS " == *" $m "* ]] && on=true
    mods+=",{\"name\":\"$m\",\"enabled\":$on}"
  done
  for l in $LOOK_LINKS; do
    ln -sfn "$l" "$WORKDIR/mods/$(basename "$l")"
    m="$(basename "$l" .zip)"; m="${m%_*}"; [[ -d "$l" ]] && m="$(basename "$l")"
    mods+=",{\"name\":\"$m\",\"enabled\":true}"
  done
else
  for m in elevated-rails quality space-age; do mods+=",{\"name\":\"$m\",\"enabled\":false}"; done
fi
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
custom-ui-scale=${LOOK_SCALE:-1.25}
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

#!/usr/bin/env bash
# Portal scenes (see docs/DEVELOPMENT.md, Portal pictures).
#   tests/scenes.sh link                  put the test mod in your game's mods folder
#                                         (it adds /freeze-world, /reset-world, /record-shot)
#   tests/scenes.sh pull [script-output]  copy recorded scenes into the repo
#                                         (default: your game's script-output)
# Then tests/look.sh portal makes their pictures.
#   FACTORIO=/path/to/bin/x64/factorio  (default: ~/Games/factorio/bin/x64/factorio)
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
FACTORIO="${FACTORIO:-$HOME/Games/factorio/bin/x64/factorio}"
GAME="$(cd "$(dirname "$FACTORIO")/../.." && pwd)"
SCENES="$REPO/tests/railbow-test/scenes"
case "${1:-}" in
  link)
    ln -sfn "$REPO/tests/railbow-test" "$GAME/mods/railbow-test"
    echo "linked: $GAME/mods/railbow-test (enable it in the game's mod list)";;
  pull)
    from="${2:-$GAME/script-output}/railbow-scenes"
    [[ -d "$from" ]] || { echo "no scenes in $from"; exit 1; }
    mkdir -p "$SCENES"
    for f in "$from"/*.lua; do
      name="$(basename "$f" .lua)"
      cp "$f" "$from/$name.json" "$SCENES/"
      echo "pulled $name"
    done
    # (the portal scenario's list of scenes)
    { echo "return {"; for f in "$SCENES"/*.json; do [[ -e "$f" ]] && echo "  \"$(basename "$f" .json)\","; done; echo "}"; } > "$SCENES/list.lua";;
  *)
    sed -n '2,8p' "$0"; exit 1;;
esac

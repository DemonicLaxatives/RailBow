#!/usr/bin/env bash
# Run a RailBow test scenario headless, isolated from your normal Factorio data.
# Usage: tests/run.sh [scenario] [extra mods...]
#   scenarios: smoke, gui, build, tracks (tests/railbow-test/scenarios/)
#   extra mods: elevated-rails quality space-age
#   FACTORIO=/path/to/bin/x64/factorio  (default: ~/Games/factorio/bin/x64/factorio)
#   WORKDIR=/some/dir                   (default: a fresh mktemp dir)
set -euo pipefail
SCENARIO="${1:-smoke}"; shift || true
EXTRA_MODS=("$@")
REPO="$(cd "$(dirname "$0")/.." && pwd)"
FACTORIO="${FACTORIO:-$HOME/Games/factorio/bin/x64/factorio}"
READ_DATA="$(cd "$(dirname "$FACTORIO")/../../data" && pwd)"
WORKDIR="${WORKDIR:-$(mktemp -d)}"

mkdir -p "$WORKDIR/mods" "$WORKDIR/write"
ln -sfn "$REPO" "$WORKDIR/mods/RailBow"
ln -sfn "$REPO/tests/railbow-test" "$WORKDIR/mods/railbow-test"

mods='{"name":"base","enabled":true},{"name":"RailBow","enabled":true},{"name":"railbow-test","enabled":true}'
for m in elevated-rails quality space-age; do
  enabled=false
  for e in "${EXTRA_MODS[@]}"; do [[ "$e" == "$m" ]] && enabled=true; done
  mods+=",{\"name\":\"$m\",\"enabled\":$enabled}"
done
echo "{\"mods\":[$mods]}" > "$WORKDIR/mods/mod-list.json"

cat > "$WORKDIR/config.ini" <<CFG
[path]
read-data=$READ_DATA
write-data=$WORKDIR/write
CFG

set +e
"$FACTORIO" -c "$WORKDIR/config.ini" --mod-directory "$WORKDIR/mods" \
  --test-scenario "railbow-test/$SCENARIO" --test-ticks 6000 > "$WORKDIR/stdout.log" 2>&1
code=$?
set -e
grep -E "Error|error|TEST|FAIL|step ok|NOTE" "$WORKDIR/stdout.log" | grep -v "Checksum" | tail -60 || true
# (the game exits with 0 when --test-ticks run out: a scenario that never finished
# hasn't passed)
if [[ $code -eq 0 ]] && ! grep -q "TEST PASS" "$WORKDIR/stdout.log"; then
  echo "FAIL the scenario didn't finish (no TEST PASS within the test ticks)"
  code=1
fi
echo "exit code: $code   (full log: $WORKDIR/stdout.log)"
exit $code

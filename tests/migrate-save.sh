#!/usr/bin/env bash
# Checks that a save from an older version loads: creates a save whose RailBow
# storage is as 1.2.5 left it (a queued calculation in the old format, with its
# script inventory; presets, one tool broken), then loads it with the current mod.
#   1. --create with a copy of the mod whose version is 0.0.1; the fixture mod
#      (tests/railbow-migration-fixture) writes the old storage in on_init.
#   2. load that save (--benchmark, a few ticks) with the real mod: the version
#      change raises on_configuration_changed, where the fixture checks.
# Usage: tests/migrate-save.sh   (FACTORIO=, WORKDIR= as for run.sh)
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
FACTORIO="${FACTORIO:-$HOME/Games/factorio/bin/x64/factorio}"
READ_DATA="$(cd "$(dirname "$FACTORIO")/../../data" && pwd)"
WORKDIR="${WORKDIR:-$(mktemp -d)}"
mkdir -p "$WORKDIR/mods" "$WORKDIR/write"
cat > "$WORKDIR/config.ini" <<CFG
[path]
read-data=$READ_DATA
write-data=$WORKDIR/write
CFG
mods='{"name":"base","enabled":true},{"name":"RailBow","enabled":true},{"name":"railbow-test","enabled":true},{"name":"railbow-migration-fixture","enabled":true}'
for m in elevated-rails quality space-age; do mods+=",{\"name\":\"$m\",\"enabled\":false}"; done
echo "{\"mods\":[$mods]}" > "$WORKDIR/mods/mod-list.json"
ln -sfn "$REPO/tests/railbow-test" "$WORKDIR/mods/railbow-test"
ln -sfn "$REPO/tests/railbow-migration-fixture" "$WORKDIR/mods/railbow-migration-fixture"

# 1. a copy of the mod, as version 0.0.1
rm -rf "$WORKDIR/mods/RailBow"
mkdir -p "$WORKDIR/mods/RailBow"
(cd "$REPO" && tar cf - --exclude=./tests --exclude=./.git --exclude=./.venv --exclude=./mod-portal .) | (cd "$WORKDIR/mods/RailBow" && tar xf -)
python3 - "$WORKDIR/mods/RailBow/info.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p)); d["version"] = "0.0.1"; json.dump(d, open(p, "w"))
PY
"$FACTORIO" -c "$WORKDIR/config.ini" --mod-directory "$WORKDIR/mods" --create "$WORKDIR/old.zip" > "$WORKDIR/create.log" 2>&1
grep -E "MIGRATION|Error|error" "$WORKDIR/create.log" || true

# 2. the real mod
rm -rf "$WORKDIR/mods/RailBow"
ln -sfn "$REPO" "$WORKDIR/mods/RailBow"
set +e
"$FACTORIO" -c "$WORKDIR/config.ini" --mod-directory "$WORKDIR/mods" \
  --benchmark "$WORKDIR/old.zip" --benchmark-ticks 20 --benchmark-runs 1 > "$WORKDIR/load.log" 2>&1
set -e
grep -E "MIGRATION|Error|error" "$WORKDIR/load.log" || true
echo "(logs: $WORKDIR/create.log, $WORKDIR/load.log)"
if grep -q "MIGRATION CHECKED" "$WORKDIR/load.log" && grep -q "MIGRATION TICKS OK" "$WORKDIR/load.log"; then
  echo "MIGRATION PASS"
else
  echo "MIGRATION FAIL"
  exit 1
fi

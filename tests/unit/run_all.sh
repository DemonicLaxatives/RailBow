#!/usr/bin/env bash
# Run every unit test (no game needed): one line per test, with its FAIL lines below.
# Usage: tests/unit/run_all.sh [lua interpreter]
set -uo pipefail
LUA="${1:-lua5.4}"
DIR="$(cd "$(dirname "$0")" && pwd)"
TESTS=(masks pattern presets progress undo)
status=0
for t in "${TESTS[@]}"; do
  out="$("$LUA" "$DIR/$t.lua" 2>&1)"
  code=$?
  last="$(tail -1 <<<"$out")"
  if [[ "$last" =~ ^[0-9]+/[0-9]+\  ]]; then line="$last"; else line="did not finish (an error, below)"; fi
  printf '%-10s %s\n' "$t" "$line"
  if (( code != 0 )); then
    status=1
    if grep -q "FAIL" <<<"$out"; then grep "FAIL" <<<"$out" | head -15; else tail -5 <<<"$out"; fi | sed 's/^/    /'
  fi
done
exit $status

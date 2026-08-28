#!/usr/bin/env bash
# smoke.sh — verify the scripts parse + the dry-run path emits sensible
# output without touching Docker state.
#
# Runs in three phases:
#   1. bash -n every script (parser check).
#   2. shellcheck if it exists (skip otherwise).
#   3. docker-prune.sh --dry-run --no-images --no-containers --no-volumes
#      --no-build-cache — should print nothing dangerous and exit 0.

set -euo pipefail

here=$(cd "$(dirname "$0")/.." && pwd)

echo "== parse check =="
for f in "$here"/bin/*.sh "$here"/tests/*.sh; do
    bash -n "$f"
    printf '  ok  %s\n' "${f#$here/}"
done

echo "== shellcheck (optional) =="
if command -v shellcheck >/dev/null 2>&1; then
    shellcheck "$here"/bin/*.sh "$here"/tests/*.sh
    echo "  shellcheck clean"
else
    echo "  shellcheck not installed — skipping"
fi

echo "== dry-run harness =="
out=$("$here"/bin/docker-prune.sh \
    --dry-run \
    --no-images --no-containers --no-volumes --no-build-cache)
printf '%s\n' "$out"

if printf '%s\n' "$out" | grep -q 'docker-prune done'; then
    echo "PASS"
    exit 0
fi

echo "FAIL — expected 'docker-prune done' marker in output" >&2
exit 1

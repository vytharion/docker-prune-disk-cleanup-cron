#!/usr/bin/env bash
# docker-disk-report.sh — read-only Docker disk auditor.
#
# Prints reclaimable bytes per category (images, containers, volumes, build
# cache) from `docker system df --format json`. Never deletes anything.
# Use it before docker-prune.sh to know what a cleanup would recover.
#
# Exit 0 always when Docker responds; 1 if docker is missing / not running.

set -euo pipefail

need() {
    command -v "$1" >/dev/null 2>&1 || {
        echo "missing required binary: $1" >&2
        exit 1
    }
}

need docker
need jq

if ! docker info >/dev/null 2>&1; then
    echo "docker daemon not reachable — is it running?" >&2
    exit 1
fi

# `docker system df --format json` emits one JSON object per line
# (Images / Containers / Local Volumes / Build Cache).
report=$(docker system df --format json)

hr() { printf '%s\n' '----------------------------------------------------'; }

hr
printf '%-18s %14s %14s\n' 'category' 'size' 'reclaimable'
hr

total_reclaim=0

while IFS= read -r line; do
    type=$(printf '%s' "$line" | jq -r '.Type')
    size=$(printf '%s' "$line" | jq -r '.Size')
    reclaim=$(printf '%s' "$line" | jq -r '.Reclaimable')

    # Reclaimable field is "3.2GB (48%)" — strip the "(NN%)" suffix.
    reclaim_size=${reclaim%% (*}

    printf '%-18s %14s %14s\n' "$type" "$size" "$reclaim_size"
done <<< "$report"

hr

# For the grand total we ask the daemon to give it in verbose bytes.
raw_bytes=$(docker system df --verbose --format '{{json .}}' \
    | jq -s 'map(.Reclaimable // 0) | add // 0' 2>/dev/null || echo 0)

if [[ "$raw_bytes" != "0" && -n "$raw_bytes" ]]; then
    gb=$(awk -v b="$raw_bytes" 'BEGIN { printf "%.2f", b / (1024*1024*1024) }')
    printf 'total reclaimable: %s GB\n' "$gb"
else
    printf 'total reclaimable: (see per-category table above)\n'
fi

printf '\nrun docker-prune.sh to actually free this space.\n'

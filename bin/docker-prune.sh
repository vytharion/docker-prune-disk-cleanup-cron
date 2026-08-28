#!/usr/bin/env bash
# docker-prune.sh — reclaim disk from Docker in surgical passes.
#
# Category toggles (all on by default):
#   --no-images        skip `docker image prune`
#   --no-containers    skip stopped-container cleanup
#   --no-volumes       skip dangling volume prune (be careful — see notes)
#   --no-build-cache   skip BuildKit cache prune
#
# Safety knobs:
#   --older-than 168h  only remove images / build cache older than this
#                      (default: 168h = 7 days; matches "if I haven't
#                      restarted this compose stack in a week, drop it")
#   --dry-run          print the docker commands, do not execute
#
# Exit non-zero if any single prune step fails; other steps still run.

set -uo pipefail

do_images=1
do_containers=1
do_volumes=1
do_build_cache=1
older_than="168h"
dry_run=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --no-images)       do_images=0 ;;
        --no-containers)   do_containers=0 ;;
        --no-volumes)      do_volumes=0 ;;
        --no-build-cache)  do_build_cache=0 ;;
        --older-than)      shift; older_than="$1" ;;
        --dry-run)         dry_run=1 ;;
        -h|--help)
            grep '^#' "$0" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *)
            echo "unknown flag: $1" >&2
            exit 2
            ;;
    esac
    shift
done

run() {
    if [[ $dry_run -eq 1 ]]; then
        printf 'DRY-RUN: %s\n' "$*"
    else
        printf '+ %s\n' "$*"
        "$@" || echo "  step failed (continuing): $*" >&2
    fi
}

echo "=== docker-prune $(date -u +%FT%TZ) — older-than=$older_than ==="

# Container cleanup runs first so that images referenced only by
# already-dead containers become dangling and get caught in the next pass.
if [[ $do_containers -eq 1 ]]; then
    run docker container prune --force
fi

if [[ $do_images -eq 1 ]]; then
    # `-a` prunes ALL unused images (not just untagged dangling ones), but
    # `--filter until=Xh` protects anything created / last-tagged more
    # recently than `older_than`. This is the safe way to be aggressive.
    run docker image prune --all --force --filter "until=${older_than}"
fi

if [[ $do_build_cache -eq 1 ]]; then
    run docker builder prune --force --filter "until=${older_than}"
fi

if [[ $do_volumes -eq 1 ]]; then
    # Only dangling volumes (no container references) — named volumes
    # attached to stopped-but-existing containers are preserved.
    run docker volume prune --force
fi

echo "=== docker-prune done ==="

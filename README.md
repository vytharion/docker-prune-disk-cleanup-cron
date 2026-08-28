# docker-prune-disk-cleanup-cron

Companion repository for the article at https://devops.nicedx.com/docker-prune-disk-cleanup-cron/.

A small, boringly reliable set of shell scripts that reclaim disk space eaten
by Docker: dangling images, stopped-container layers, orphan volumes, and the
BuildKit build cache. Ships with a weekly systemd timer so the box never
wakes up at 3 AM with a full disk again.

## What this project demonstrates

1. A dry-run auditor (`docker-disk-report.sh`) that prints exactly what the
   Docker daemon is holding on the filesystem before you touch anything.
2. An idempotent cleanup script (`docker-prune.sh`) with per-category
   toggles so you can trim images without nuking your named volumes.
3. An age-aware image sweep (`--older-than 168h`) that only removes images
   your compose stack has not restarted from this week.
4. A systemd service + timer pair (`etc/systemd/`) that runs the sweep every
   Sunday at 04:30 with journal logging and a hard timeout.
5. A cron alternative for hosts without systemd, including the correct
   `PATH` + `flock` incantation so overlapping runs cannot corrupt each
   other.

## Tech stack

- Bash 4+ (POSIX-adjacent — no arrays used outside functions)
- Docker Engine 24+ (build cache prune requires BuildKit)
- systemd 245+ OR cron + `flock` (util-linux)
- `jq` for parsing `docker system df --format json`

## Prerequisites

- A Linux host running Docker Engine 24 or newer.
  Install: https://docs.docker.com/engine/install/
- `jq` on the PATH. `apt install jq` / `dnf install jq` / `brew install jq`.
- Sudo access to install the systemd unit files (optional — skip if you
  prefer the cron path).

## Quick start

```bash
git clone https://github.com/vytharion/docker-prune-disk-cleanup-cron.git
cd docker-prune-disk-cleanup-cron
chmod +x bin/*.sh
./bin/docker-disk-report.sh
```

Expected output: a two-column report of reclaimable bytes per category
(images, containers, volumes, build cache) with a final total in GB.
Nothing is deleted.

## Commit walkthrough

Step through the lessons chronologically. Each commit leaves the tree in a
runnable state — `./bin/docker-disk-report.sh` works at every commit past
lesson 1.

| Step | Commit | Description |
|---|---|---|
| 0 | [`b291ec9`](https://github.com/vytharion/docker-prune-disk-cleanup-cron/commit/b291ec9) | Project scaffold — README, LICENSE, .gitignore. |
| 1 | [`91ac9d4`](https://github.com/vytharion/docker-prune-disk-cleanup-cron/commit/91ac9d4) | Read-only disk auditor built on `docker system df` + `jq`. |
| 2 | [`ecde527`](https://github.com/vytharion/docker-prune-disk-cleanup-cron/commit/ecde527) | `docker-prune.sh` with per-category toggles and `--older-than` safety. |
| 3 | [`522990c`](https://github.com/vytharion/docker-prune-disk-cleanup-cron/commit/522990c) | systemd service + weekly Sun 04:30 timer with 15-minute jitter. |
| 4 | [`30910c4`](https://github.com/vytharion/docker-prune-disk-cleanup-cron/commit/30910c4) | Cron alternative + `smoke.sh` dry-run harness. |

To replay a specific step:

```bash
git checkout 522990c
bash tests/smoke.sh
```

## Repo layout

```
bin/
  docker-disk-report.sh   — read-only auditor, prints reclaim estimate
  docker-prune.sh         — the actual cleanup, per-category toggles
etc/
  systemd/
    docker-prune.service  — one-shot unit that invokes docker-prune.sh
    docker-prune.timer    — weekly Sun 04:30 trigger
  cron/
    docker-prune.cron     — /etc/cron.d snippet for non-systemd hosts
tests/
  smoke.sh                — bash smoke test — runs the report in dry-run mode
```

## License

MIT.

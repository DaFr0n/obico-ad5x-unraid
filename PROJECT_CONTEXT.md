# Obico AD5X / ZMOD Community Package — Project Context

## Purpose

This package preserves the custom compatibility work required to run a self-hosted Obico installation on Unraid with a FlashForge AD5X printer running ZMOD.

It is a compatibility layer around the upstream projects. It is **not** an official Obico, FlashForge, ZMOD, or Unraid project.

The package is intended to provide:

- recovery material if the working installation is lost;
- the custom patches used by the current known-good installation;
- Unraid Docker templates;
- installation and verification scripts;
- configuration examples;
- enough technical context to continue development safely in a future session.

## Current Target

Primary environment:

- Unraid
- FlashForge AD5X
- ZMOD firmware/software
- Self-hosted Obico
- Moonraker-Obico
- Coturn TURN server
- Redis

Expected Docker containers:

- `obico`
- `moonraker-obico`
- `obico-turn`

## Current Images

```text
ghcr.io/dafr0n/obico-ad5x:latest
ghcr.io/dafr0n/moonraker-obico-ad5x:latest
ghcr.io/dafr0n/obico-turn:latest             (host networking, unmodified Coturn)
```

Each image has its own repository, which builds, tests and publishes it:

- `obico-ad5x`: this repository, from `ghcr.io/imagegenius/obico:latest`
- `moonraker-obico-ad5x`: https://github.com/DaFr0n/moonraker-obico-ad5x
- `obico-turn`: https://github.com/DaFr0n/obico-turn
- `obico-ml-intel` (optional): https://github.com/DaFr0n/obico-ml-intel

Every repository checks upstream each Monday, rebuilds only if it changed, and records
what it built from in `upstream.txt`. GitHub switches off scheduled builds after 60 days
without a commit; these records normally prevent that.

`scripts/test-images.sh` tests this repository's image together with the published
Moonraker-Obico and TURN images, including an upgrade from package 1.x.

## Moonraker-Obico Image

The AD5X/ZMOD Moonraker configuration does not use the API-key authentication
expected by the standard Moonraker-Obico client.

`zmod-entrypoint.sh` in the moonraker-obico-ad5x repository edits the upstream files in place. It runs
during the image build, so an incompatible upstream change fails the build:

- disables automatic `self.ensure_api_key()` (required);
- removes the websocket `X-Api-Key` header (required);
- sets `bandwidth_throttle = 0.0005` for the webcam, which raised the AD5X from about
  1-2 FPS to near the camera's 8-9 snapshots per second.

Whole-file replacements are avoided on purpose: package 1.x used them and they broke
when upstream changed (fixed once on 27 November 2026 by adding `relay_renewal_due`).

Mounts:

```text
/mnt/cache/appdata/moonraker-obico/config -> /opt/printer_data/config [rw]
/mnt/cache/appdata/moonraker-obico/logs   -> /opt/printer_data/logs   [rw]
```

The container runs as user 1000, which must own both folders. It does not need
`turnserver.conf`; that old mount was removed.

## Obico Server Image

Obico Server has built-in relay support since 2026.11.26 (`backend/lib/relay.py`),
configured with `RELAY_HOST` and `RELAY_SECRETS`. It hardcodes ports 80 and 443.

`obico/entrypoint.sh` changes them to `RELAY_PORT` (default 3478), keeps the printer on
UDP as in package 1.x, and accepts the old `TURN_*` variable names. If it cannot apply
the edit, it starts the server without a relay so that failure detection keeps working.

Upstream PRs #1157 and #130, which package 1.x was based on, were closed without
merging on 5 December 2026.

## CPU Limit

The Unraid template limits the whole `obico` container to 4 CPUs with `--cpus=4`. The
ImageGenius image runs the ML API, web server, Celery and cron in one container, so
upstream's separate limit for `ml_api` cannot be used. The running container should
report `NanoCpus=4000000000`.

## Why the Moonraker-Obico Wrapper Exists

The AD5X/ZMOD Moonraker configuration does not use the API-key authentication
expected by the standard Moonraker-Obico client.

`zmod-entrypoint.sh` in the moonraker-obico-ad5x repository edits the upstream files in place at startup:

- disables automatic `self.ensure_api_key()` (required; the container stops if missing);
- removes the websocket `X-Api-Key` header (required; the container stops if missing);
- sets `bandwidth_throttle = 0.0005` for the webcam (optional; only warns if missing).

It then starts the normal upstream entrypoint. Whole-file replacements are avoided
on purpose: package 1.x used them and they broke when upstream changed.

## Moonraker-Obico Mount Layout

```text
/mnt/cache/appdata/moonraker-obico/patch/zmod-entrypoint.sh -> /zmod-entrypoint.sh     [ro]
/mnt/cache/appdata/moonraker-obico/config                   -> /opt/printer_data/config [rw]
/mnt/cache/appdata/moonraker-obico/logs                     -> /opt/printer_data/logs   [rw]
```

Installations upgraded from 1.x may also mount the patch folder at `/zmod-patch`.
It is no longer used and does no harm.

## Obico Server Relay Wrapper

`obico/entrypoint.sh` is installed at `/config/turn-patch/entrypoint.sh`. The folder
keeps its 1.x name so that existing containers still find it.

Obico Server has built-in relay support since 2026.11.26 (`backend/lib/relay.py`),
configured with `RELAY_HOST` and `RELAY_SECRETS`. It hardcodes ports 80 and 443. The
wrapper changes them to `RELAY_PORT` (default 3478), accepts the old `TURN_*` variable
names, and starts the server without a relay if it cannot apply the edit.

Upstream PRs #1157 and #130, which package 1.x was based on, were closed without
merging on 5 December 2026.

## Coturn

Coturn is used without modification.

Known-good configuration characteristics:

```text
listening-port=3478
use-auth-secret
static-auth-secret=<private 64-character secret>
min-port=49160
max-port=49200
```

The actual TURN secret is deliberately excluded from this package.

The same secret must be supplied to:

```text
turnserver.conf
```

and the Obico container's:

```text
RELAY_SECRETS
```

environment variable.

The two values must match exactly.

The obico-turn repository includes `generate-turn-secret.sh`, which generates a new 64-character hexadecimal secret using:

```text
openssl rand -hex 32
```

## Secrets and Private State

The package deliberately does **not** contain:

- TURN secret;
- `turn-secret.txt`;
- Moonraker-Obico printer authentication token;
- Obico database;
- Redis credentials;
- private runtime configuration;
- installation-specific LAN IP addresses;
- installation-specific public IP addresses;
- logs;
- Docker volumes.

These must remain outside any public/community distribution.

A private backup should separately preserve:

```text
/mnt/cache/appdata/obico/
/mnt/cache/appdata/moonraker-obico/
/mnt/cache/appdata/obico-turn/
```

if full disaster recovery is required.

## Important Recovery Rule

Do not blindly overwrite an existing working installation.

The installer is designed to stop when it detects existing sensitive configuration such as:

```text
/mnt/cache/appdata/obico-turn/turnserver.conf
/mnt/cache/appdata/moonraker-obico/config/moonraker-obico.cfg
```

Preserve existing working configuration before performing recovery work.

## Known Package Contents

```text
README.md  UPGRADING.md  RECOVERY.md  UPSTREAM.md  PROJECT_CONTEXT.md
THIRD_PARTY_NOTICES.md  VERSION  .gitignore  LICENSES/
obico/             Dockerfile, entrypoint.sh
.github/workflows/ publish.yml
scripts/           install.sh, restore.sh, test-images.sh, verify.sh
templates/         Obico-AD5X.xml
```

## Future Code Changes

When investigating a future failure after an upstream Docker image update:

1. Identify the exact image/tag currently running.
2. Compare the expected upstream source file/function against the patch.
3. Do not assume line numbers remain valid.
4. Check whether the upstream project has incorporated the required functionality.
5. Check the relevant upstream PR/commit before changing the local patch.
6. Preserve the ZMOD compatibility requirement separately from TURN functionality.
7. Validate the running container after changing a patch.
8. Update this package if the known-good implementation changes.

The most important files to review first are `obico/entrypoint.sh` here and
`zmod-entrypoint.sh` in moonraker-obico-ad5x, against the upstream files listed in UPSTREAM.md.

## Validation

The package should pass:

- shell syntax checks;
- XML well-formedness checks;
- private IP/secret audits;
- required-file checks;
- backup/temporary-file checks.

The package should not contain installation-specific credentials or private runtime state.

## Licensing / Attribution

The images contain modified upstream open-source projects. The repository itself no longer contains copied upstream files.

The upstream project licences and attribution notices must be retained where applicable.

Relevant upstream projects:

- TheSpaghettiDetective / Obico Server
- TheSpaghettiDetective / Moonraker-Obico
- Coturn

The package is intended to preserve attribution and provide the relevant upstream references rather than present upstream code as original work.

See `UPSTREAM.md` for the upstream project and PR references.

## Current Status

Known-good. 2.0.0 is tested automatically with Redis and Coturn in GitHub Actions, and
was confirmed on the live Unraid installation on 28 December 2026: printer connection,
Intel ML detection, and the webcam both at home and over mobile data. The images contain everything
the containers need; the rest of the package is for installation, recovery and reference.

## Change History

### Initial known-good package

Date:

```text
2026-09-27
```

Major components:

- ZMOD Moonraker authentication compatibility;
- Moonraker-Obico TURN integration;
- Obico server-side TURN integration;
- Coturn configuration;
- Unraid templates;
- installer;
- verification script;
- recovery documentation.

The package was intentionally reduced from an earlier development snapshot by removing the full upstream Obico source tree and troubleshooting/backup files. The final package was approximately 33 MB.

### 2.0.0

Date: 2026-12-28

- Replaced the PR #1157 and PR #130 files and the bundled frontend with Obico's built-in relay.
- Reduced the patches to small edits, published as tested container images.
- Added `UPGRADING.md` and `scripts/test-images.sh`.
- `install.sh` now gives user 1000 its Moonraker-Obico config and log folders.
- Rebuilt `scripts/verify.sh`, which had been corrupted.
- `scripts/restore.sh` now uses `install.sh`; `RESTORE_README.md` was merged into `RECOVERY.md`.

### 2.1.0

Date: 2026-12-28

- Listed all upstream projects, sources and licences in every repository.
- Moved the Moonraker-Obico and TURN images, templates and config examples to their own
  repositories. The image addresses did not change.

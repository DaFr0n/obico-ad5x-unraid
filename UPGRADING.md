# Upgrading from 1.x to 2.0.0

Version 1.x copied whole upstream files into the containers at startup. Those files do
not match Obico Server 2026.11.26 or later, so do not update the old `obico` container.
Version 2 uses ready-made images instead.

## Before you start

- Wait until no print is running.
- Record the images you run now, so that you can go back:

  ```bash
  for c in obico moonraker-obico obico-turn; do
    img=$(docker inspect -f '{{.Image}}' "$c")
    echo "$c: $(docker image inspect -f '{{join .RepoDigests ", "}}' "$img")"
  done
  ```

- Stop `moonraker-obico`, `obico` and, if you use it, `obico-ml-intel`. Then back up
  these folders. The new server changes its database, so going back needs this backup:

  ```text
  /mnt/cache/appdata/obico
  /mnt/cache/appdata/moonraker-obico
  /mnt/cache/appdata/obico-turn
  ```

## Steps

In Unraid, edit each container (with Advanced View on for Extra Parameters):

1. `obico`
   - Repository: `ghcr.io/dafr0n/obico-ad5x:latest`
   - Extra Parameters: remove `--entrypoint /config/turn-patch/entrypoint.sh` and keep
     `--cpus=4`
   - If a reverse proxy or Cloudflare Tunnel is in front of Obico, add the variable
     `NUM_TRUSTED_PROXIES` (`1` for one proxy)
2. `moonraker-obico`
   - Repository: `ghcr.io/dafr0n/moonraker-obico-ad5x:latest`
   - Extra Parameters: remove `--entrypoint /zmod-entrypoint.sh`
3. `obico-turn` (optional; the official `coturn/coturn` image also keeps working)
   - Repository: `ghcr.io/dafr0n/obico-turn:latest`
   - Its other settings stay the same.
4. If you use `obico-ml-intel`, recreate it. It shares the network of the `obico`
   container and loses it when `obico` is recreated.
5. Run `bash scripts/verify.sh`.
6. Open the webcam from outside your home network, for example on mobile data.

Removing the two `--entrypoint` settings matters: with them, the old patch still runs.

## What to expect

- Your existing `TURN_SERVER`, `TURN_SECRET` and `TURN_PORT` variables still work.
  You can rename them to `RELAY_HOST`, `RELAY_SECRETS` and `RELAY_PORT` later.
  `TURN_TRANSPORTS` is no longer used.
- Router port forwarding and `turnserver.conf` stay the same.
- If you never set `DJANGO_SECRET_KEY`, everyone signs in again once.
- `/config/.django_secret_key` may now exist. Keep it in your backups.
- The folders `obico/turn-patch` and `moonraker-obico/patch`, and their mounts, are no
  longer used. Keep them until you are happy with the new version.

## Going back

Stop the containers, restore the three appdata folders from your backup, set each
Repository to the digest you recorded (for example
`ghcr.io/imagegenius/obico@sha256:...`), and add the `--entrypoint` settings again.

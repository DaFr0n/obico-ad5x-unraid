# Upgrading from 1.x to 2.0.0

Version 1.x replaced whole upstream files. Those files do not match Obico Server
2026.11.26 or later. Version 2 uses Obico's built-in video relay support and only
makes small edits when the containers start.

Do not update the `obico` container image while the 1.x files are in place.

## Before you start

- Wait until no print is running.
- Record the images you run now, so that you can go back:

  ```bash
  for c in obico moonraker-obico obico-turn; do
    img=$(docker inspect -f '{{.Image}}' "$c")
    echo "$c: $(docker image inspect -f '{{join .RepoDigests ", "}}' "$img")"
  done
  ```

## Steps

1. Stop `moonraker-obico`, `obico` and, if you use it, `obico-ml-intel`.
2. Back up these folders. The new server changes its database, so going back
   needs this backup:

   ```text
   /mnt/cache/appdata/obico
   /mnt/cache/appdata/moonraker-obico
   /mnt/cache/appdata/obico-turn
   ```

3. From this package directory, run `bash scripts/upgrade.sh`. It backs up the
   old patch files and installs the new wrappers.
4. If a reverse proxy or Cloudflare Tunnel is in front of Obico, add the variable
   `NUM_TRUSTED_PROXIES` to the `obico` container (`1` for one proxy).
5. Update `obico` with **Force Update** in Unraid, then `moonraker-obico` and
   `obico-turn`. A restart alone is not enough, because the old files stay inside
   the existing containers.
6. If you use `obico-ml-intel`, recreate it now. It shares the network of the
   `obico` container and loses it when `obico` is recreated.
7. Run `bash scripts/verify.sh`.
8. Open the webcam from outside your home network, for example on mobile data.

## What to expect

- Your existing `TURN_SERVER`, `TURN_SECRET` and `TURN_PORT` variables still work.
  You can rename them to `RELAY_HOST`, `RELAY_SECRETS` and `RELAY_PORT` later.
  `TURN_TRANSPORTS` is no longer used.
- Router port forwarding and `turnserver.conf` stay the same.
- If you never set `DJANGO_SECRET_KEY`, everyone signs in again once.
- `/config/.django_secret_key` may now exist. Keep it in your backups.

## Going back

Stop the containers, restore the three appdata folders from your backup, and set
each container's repository to the digest you recorded, for example
`ghcr.io/imagegenius/obico@sha256:...`.

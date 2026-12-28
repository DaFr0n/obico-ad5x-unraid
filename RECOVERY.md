# Obico AD5X/ZMOD Recovery

`scripts/restore.sh` recreates the Moonraker-Obico and Coturn configuration
files. It does **not** create, delete, stop or modify Docker
containers, and it refuses to overwrite existing configuration.

This package does not contain the Obico database, printer authentication tokens,
the live TURN secret, logs, timelapses or your own settings. For a complete
recovery, restore your backup of these folders instead:

```text
/mnt/cache/appdata/obico
/mnt/cache/appdata/moonraker-obico
/mnt/cache/appdata/obico-turn
```

## Rebuilding without a backup

1. As root on Unraid, from this package directory, run `bash scripts/restore.sh`.
   It asks for the Unraid, public, printer and Obico IP addresses. The Obico
   address is the same as Unraid's unless the container has its own IP.
2. Start Redis. The Obico template's `REDIS_URL` must point to it.
3. Install the [Obico-TURN.xml](https://github.com/DaFr0n/obico-turn/blob/main/Obico-TURN.xml) template and start it.
4. Install the [Obico-AD5X.xml](templates/Obico-AD5X.xml) template. Set `RELAY_SECRETS` to the contents of
   `/mnt/cache/appdata/obico-turn/turn-secret.txt`, then start it.
5. Create the admin account, add the printer, and put its token in
   `/mnt/cache/appdata/moonraker-obico/config/moonraker-obico.cfg`.
6. Install the [Moonraker-Obico-AD5X.xml](https://github.com/DaFr0n/moonraker-obico-ad5x/blob/main/Moonraker-Obico-AD5X.xml) template and start it.
7. Forward UDP and TCP 3478 and UDP 49160-49200 from your router to Unraid.
8. Run `bash scripts/verify.sh`, then test the webcam, including from outside your
   home network.

If you still have the original TURN secret, you can use it instead of the new one. It
must be the same in `static-auth-secret` in `turnserver.conf` and in `RELAY_SECRETS`.
Restart both containers after changing it.

If your public IP address changes, update `external-ip` in `turnserver.conf` and
restart `obico-turn`.

## If the containers or appdata still exist

Do not rebuild over them. Back up the three folders above first. If the containers are
missing but appdata is intact, reinstall the templates with your existing settings.

Backups contain private data, including the TURN secret, printer token and database.
Never upload them to a public repository.

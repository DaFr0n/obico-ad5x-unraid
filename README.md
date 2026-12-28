# Obico Self-Hosted for FlashForge AD5X + ZMOD on Unraid

<p align="center">
  <img src="assets/obico-icon.png" alt="Obico owl icon" width="160">
</p>

Community compatibility package for running a self-hosted Obico installation
with a FlashForge AD5X running [ZMOD](https://github.com/ghzserg/zmod), using
Unraid Docker containers.

This project provides:

- AD5X/ZMOD compatibility for [Moonraker-Obico](https://github.com/TheSpaghettiDetective/moonraker-obico)
- Setup of [Obico Server](https://github.com/TheSpaghettiDetective/obico-server)'s built-in video relay with a local TURN server
- Ready-made container images, checked weekly against upstream and tested before release
- Installation and verification scripts for the whole setup

This is an unofficial community project and is not affiliated with Obico,
FlashForge, ZMOD, Coturn or Unraid.

**Upgrading from 1.x?** Follow [UPGRADING.md](UPGRADING.md) before you update any
container.

## Why is this needed?

Two compatibility issues are addressed.

### 1. AD5X/ZMOD Moonraker authentication

The AD5X/ZMOD Moonraker installation accepts unauthenticated local API
connections but has API-key authentication disabled.

Moonraker-Obico normally obtains a Moonraker API key and subsequently sends it
with its requests. On this configuration Moonraker rejects the supplied key.

The [moonraker-obico-ad5x](https://github.com/DaFr0n/moonraker-obico-ad5x) image turns this off, without modifying
the printer. It also raises the webcam frame rate.

### 2. Video relay port

Since release 2026.11.26, Obico Server can give the web page, the mobile app and
the printer the address of your own TURN relay. Moonraker-Obico uses it from
version 2.2.7. Upstream hardcodes ports 80 and 443 for the relay. Unraid's web
interface normally uses port 80, so the Obico image changes the relay port to 3478.

A local [Coturn](https://github.com/coturn/coturn) container provides the relay.

## Architecture

    AD5X / ZMOD
       |
       | Moonraker :7125
       |
       v
    moonraker-obico
       |
       | Obico API / WebRTC signalling
       |
       v
    Obico Server
       |
       | TURN credentials
       |
       v
    Coturn
       |
       | WebRTC relay
       |
       v
    Browser / Obico Client

No modifications to Klipper, Moonraker or ZMOD on the printer are required.

## Images

| Container | Image | Repository |
|---|---|---|
| `obico` | `ghcr.io/dafr0n/obico-ad5x` | This one |
| `moonraker-obico` | `ghcr.io/dafr0n/moonraker-obico-ad5x` | [moonraker-obico-ad5x](https://github.com/DaFr0n/moonraker-obico-ad5x) |
| `obico-turn` | `ghcr.io/dafr0n/obico-turn` | [obico-turn](https://github.com/DaFr0n/obico-turn) |
| `obico-ml-intel` (optional) | `ghcr.io/dafr0n/obico-ml-intel` | [obico-ml-intel](https://github.com/DaFr0n/obico-ml-intel) |

- `latest` is built from `main`. Every Monday it is rebuilt if there is a new upstream
  image, which [`upstream.txt`](upstream.txt) records.
- Every `latest` build also gets a dated tag, such as `2.0.0-20261228`. Use one to
  stay on, or return to, a known version.
- Other branches publish a tag with the branch name, for testing.

Nothing is published unless `scripts/test-images.sh` passes. It runs the
Obico image with Redis and the other two images, sends traffic through the relay, and
upgrades a package 1.x database.

## Persistent directories

Recommended Unraid locations:

    /mnt/cache/appdata/obico
    /mnt/cache/appdata/moonraker-obico
    /mnt/cache/appdata/obico-turn

The Docker containers themselves can therefore be recreated without losing
the persistent configuration.

## Network requirements

The Obico Web UI normally uses:

    TCP 3334

Coturn uses:

    UDP 3478
    TCP 3478
    UDP 49160-49200

For remote WebRTC access, forward the Coturn ports from the Internet router
to the Unraid server:

    UDP 3478        -> UNRAID_IP:3478
    TCP 3478        -> UNRAID_IP:3478
    UDP 49160-49200 -> UNRAID_IP:49160-49200

Do not forward these ports to the printer.

## TURN configuration

`scripts/install.sh` creates the secret and `turnserver.conf` for a new installation.
To do it by hand, see [obico-turn](https://github.com/DaFr0n/obico-turn).

Use exactly the same secret in:

1. Coturn:

       static-auth-secret=YOUR_SECRET

2. Obico environment:

       RELAY_SECRETS=YOUR_SECRET

The secret must never be committed to a public repository.

The Obico container also requires:

    RELAY_HOST=YOUR_UNRAID_IP
    RELAY_PORT=3478

The names used by package 1.x (`TURN_SERVER`, `TURN_SECRET`, `TURN_PORT`) still
work.

See [turnserver.conf.example](https://github.com/DaFr0n/obico-turn/blob/main/turnserver.conf.example).

Keep Coturn's `verbose` option disabled. Verbose mode can generate very large
daily log files under `/var/tmp` inside the container and consume the
container's writable layer. The Unraid template bind-mounts the persistent
host configuration at `/mnt/cache/appdata/obico-turn/turnserver.conf`, so
make configuration changes in that host file rather than only editing the
container's copy. The verification script checks that verbose mode is off.

## Coturn external IP

Coturn must know both the public Internet IPv4 address and the LAN address of
the Unraid server:

    external-ip=YOUR_PUBLIC_IPV4/YOUR_UNRAID_IP

If the public IPv4 address changes, this value must be updated and Coturn
restarted.

This is particularly important for Internet WebRTC connectivity.

## moonraker-obico configuration

Copy
[moonraker-obico.cfg.example](https://github.com/DaFr0n/moonraker-obico-ad5x/blob/main/moonraker-obico.cfg.example)
to:

    /mnt/cache/appdata/moonraker-obico/config/moonraker-obico.cfg

Replace:

    YOUR_OBICO_SERVER_IP
    YOUR_AD5X_IP
    YOUR_LINKED_PRINTER_AUTH_TOKEN

with values appropriate to the installation.

Do not publish the resulting configuration because it contains the linked
printer authentication token.

## Updating containers

Update the containers in Unraid as usual. If upstream changes the code that an
image depends on, the build fails and `latest` stays on the last working version.

Back up appdata before updating, and run `scripts/verify.sh` afterwards.

If you run the ML API in a container that shares the `obico` network, such as
[obico-ml-intel](https://github.com/DaFr0n/obico-ml-intel), recreate it whenever
you recreate `obico`.

## Security

Never publish:

- TURN shared secrets
- Obico linked-printer authentication tokens
- Obico databases
- private application configuration
- other credentials from appdata

If `DJANGO_SECRET_KEY` is not set, the server generates its own key and keeps it in
`/config/.django_secret_key`. Include that file in your backups. If you already set
`DJANGO_SECRET_KEY`, keep its current value.

If a reverse proxy is in front of Obico, set `NUM_TRUSTED_PROXIES` to the number of
proxies. See
[Obico's reverse proxy guide](https://www.obico.io/docs/server-guides/advanced/reverse-proxy/).

Example configuration files in this repository contain placeholders only.

## Verification

After installation run:

    ./scripts/verify.sh

The script checks the local Docker/container configuration and patch state.

A successful local verification does not by itself prove that router port
forwarding or remote NAT traversal is correctly configured. Final validation
should include opening the Obico WebRTC camera from outside the home network.

## Unraid templates

`templates/Obico-AD5X.xml` is the template for the Obico container. The other
templates are in their own repositories. They are based on exports from Unraid dockerMan. They have not been certified as Community Applications templates.

Review and test them through Unraid dockerMan before submitting them to
Community Applications. Replace example values with the values for the target
installation.

## Upstream projects, source and attribution

| Project | Used for | Licence |
|---|---|---|
| [Obico Server](https://github.com/TheSpaghettiDetective/obico-server) by TheSpaghettiDetective | The application | AGPL-3.0 |
| [docker-obico](https://github.com/imagegenius/docker-obico) by ImageGenius | The base image | GPL-3.0 |
| [Moonraker-Obico](https://github.com/TheSpaghettiDetective/moonraker-obico) by TheSpaghettiDetective | Built in [moonraker-obico-ad5x](https://github.com/DaFr0n/moonraker-obico-ad5x) | AGPL-3.0 |
| [Coturn](https://github.com/coturn/coturn) by the Coturn project | Built in [obico-turn](https://github.com/DaFr0n/obico-turn) | BSD 3-Clause |
| [Z-Mod](https://github.com/ghzserg/zmod) by ghzserg | The printer software this setup is adapted for. Not included | Apache-2.0 |

The Obico image changes one upstream file at startup, `backend/lib/relay.py`.
[`obico/entrypoint.sh`](obico/entrypoint.sh) contains every change. The image's labels
record the exact upstream image and the commit of this repository.

Version 1.x used pull requests
[#1157](https://github.com/TheSpaghettiDetective/obico-server/pull/1157) and
[#130](https://github.com/TheSpaghettiDetective/moonraker-obico/pull/130) by
[ddm-j](https://github.com/ddm-j), which upstream has since replaced with its own relay
support.

See [UPSTREAM.md](UPSTREAM.md) for the upstream code that each change depends on, and
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and
[LICENSES/AGPL-3.0.txt](LICENSES/AGPL-3.0.txt) for licensing.

**Icon:** the owl logo belongs to Obico (TheSpaghettiDetective). It is used here only to show what
this image is for, and does not mean that the project is official or endorsed.

## Status

Initial community package: experimental.

Known working environment:

- FlashForge AD5X
- ZMOD
- Unraid
- self-hosted Obico
- Moonraker-Obico
- Coturn
- MJPEG WebRTC camera streaming

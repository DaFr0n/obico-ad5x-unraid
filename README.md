# Obico Self-Hosted for FlashForge AD5X + ZMOD on Unraid

Community compatibility package for running a self-hosted Obico installation
with a FlashForge AD5X running [ZMOD](https://github.com/ghzserg/zmod), using
Unraid Docker containers.

This project provides:

- AD5X/ZMOD compatibility for [Moonraker-Obico](https://github.com/TheSpaghettiDetective/moonraker-obico)
- Setup of [Obico Server](https://github.com/TheSpaghettiDetective/obico-server)'s built-in video relay with a local TURN server
- [Coturn](https://github.com/coturn/coturn) configuration examples
- Ready-made container images, rebuilt and tested weekly against upstream
- Improved MJPEG WebRTC performance for the AD5X camera
- Configuration examples and verification tools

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

The included startup wrapper disables API-key acquisition and the X-Api-Key
WebSocket header without modifying the printer.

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

| Image | Built from |
|---|---|
| `ghcr.io/dafr0n/obico-ad5x` | `ghcr.io/imagegenius/obico:latest` |
| `ghcr.io/dafr0n/moonraker-obico-ad5x` | `ghcr.io/thespaghettidetective/moonraker-obico:latest` |
| `coturn/coturn` | Used unmodified |

- `latest` is built from `main`, and again every Monday to pick up upstream releases.
- Every `latest` build also gets a dated tag, such as `2.0.0-20261228`. Use one to
  stay on, or return to, a known version.
- Other branches publish a tag with the branch name, for testing.

Nothing is published unless `scripts/test-images.sh` passes. It starts the images with
Redis and Coturn, sends traffic through the relay, and upgrades a package 1.x database.

## Containers and original projects

The tested installation uses:

- Obico Server container: [ImageGenius docker-obico](https://github.com/imagegenius/docker-obico)
  - Application source: [TheSpaghettiDetective/obico-server](https://github.com/TheSpaghettiDetective/obico-server)
- Moonraker client: [TheSpaghettiDetective/moonraker-obico](https://github.com/TheSpaghettiDetective/moonraker-obico)
- TURN relay: [Coturn](https://github.com/coturn/coturn)
- Printer firmware modification: [ZMOD](https://github.com/ghzserg/zmod)

The ImageGenius repository builds the Obico Docker image used by this package;
it is separate from the upstream Obico Server application repository.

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

Generate a random TURN shared secret:

    ./scripts/generate-turn-secret.sh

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

See [config-examples/turnserver.conf.example](config-examples/turnserver.conf.example).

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
[config-examples/moonraker-obico.cfg.example](config-examples/moonraker-obico.cfg.example)
to:

    /mnt/cache/appdata/moonraker-obico/config/moonraker-obico.cfg

Replace:

    YOUR_OBICO_SERVER_IP
    YOUR_AD5X_IP
    YOUR_LINKED_PRINTER_AUTH_TOKEN

with values appropriate to the installation.

Do not publish the resulting configuration because it contains the linked
printer authentication token.

## Webcam performance

The tested AD5X snapshot endpoint was capable of approximately 8-9 snapshots
per second.

The standard MJPEG WebRTC implementation introduced additional per-packet
delay which resulted in approximately 1-2 FPS on this setup.

The image changes:

    bandwidth_throttle = 0.004

to:

    bandwidth_throttle = 0.0005

On the tested AD5X this substantially improved WebRTC camera frame rate while
remaining below the camera/snapshot endpoint's practical limit.

## Updating containers

Update the containers in Unraid as usual. If upstream changes the code that these
images depend on, the build fails and `latest` stays on the last working version.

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

The `templates` directory contains development copies exported from Unraid
dockerMan. They have not been certified as Community Applications templates.

Review and test them through Unraid dockerMan before submitting them to
Community Applications. Replace example values with the values for the target
installation.

## Upstream projects, source and attribution

See [UPSTREAM.md](UPSTREAM.md) for the original projects and the upstream code that
each edit depends on.

See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for third-party code and
licensing information.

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

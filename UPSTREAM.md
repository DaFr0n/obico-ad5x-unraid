# Upstream Projects, Patch Sources and Attribution

This project packages compatibility changes for running a self-hosted Obico
installation on Unraid with FlashForge AD5X printers running ZMOD.

It is an unofficial community project. It is not maintained by, endorsed by,
or affiliated with Obico, FlashForge, ZMOD, Coturn, ImageGenius or Unraid.

## Obico Server

- **Original application:** [TheSpaghettiDetective/obico-server](https://github.com/TheSpaghettiDetective/obico-server)
- **Docker image used:** [ImageGenius/docker-obico](https://github.com/imagegenius/docker-obico)
- **Checked release:** [2026.12.22](https://github.com/TheSpaghettiDetective/obico-server/releases/tag/2026.12.22), commit `3c9c9d331dce33638d64bd024de84fb7119f0a1d`

`obico/entrypoint.sh` edits the two URL lists in `backend/lib/relay.py`, which
hardcode ports 80 and 443. Nothing else is changed.

Package 1.x used [PR #1157](https://github.com/TheSpaghettiDetective/obico-server/pull/1157)
by [ddm-j](https://github.com/ddm-j). It was closed without merging on 5 December
2026, after upstream added its own relay support in 2026.11.26.

## Moonraker-Obico

- **Original project:** [TheSpaghettiDetective/moonraker-obico](https://github.com/TheSpaghettiDetective/moonraker-obico)
- **Checked versions:** 2.2.7, 2.2.8 and `master` at `044b2cebb9dc2f2a3151559b7c64b4d93b9a95f1`

The image is built in [moonraker-obico-ad5x](https://github.com/DaFr0n/moonraker-obico-ad5x). Its `zmod-entrypoint.sh` makes three
edits:

- `moonraker_conn.py`: turns off the `ensure_api_key()` call
- `moonraker_conn.py`: removes the `X-Api-Key` websocket header
- `webcam_stream.py`: changes `bandwidth_throttle` from `0.004` to `0.0005`

Package 1.x used [PR #130](https://github.com/TheSpaghettiDetective/moonraker-obico/pull/130)
by [ddm-j](https://github.com/ddm-j). It was closed without merging on 5 December
2026. Version 2.2.7 and later take the relay from the server.

## ZMOD / FlashForge AD5X

- **ZMOD project and source:** [ghzserg/zmod](https://github.com/ghzserg/zmod)
- **ZMOD documentation:** [ZMOD documentation](https://ghzserg.github.io/)
- **AD5X documentation:** [AD5X guide](https://github.com/ghzserg/zmod/blob/main/docs/en/AD5X.md)

This package does not bundle or redistribute ZMOD firmware. It works around
the Moonraker API-key authentication configuration used by the target
AD5X/ZMOD installation. Check the ZMOD documentation and compatibility
notes for the printer's firmware version before making printer-side changes.

## ImageGenius Docker image

- **Docker image source:** [imagegenius/docker-obico](https://github.com/imagegenius/docker-obico)
- **Container package:** [ghcr.io/imagegenius/obico](https://github.com/orgs/imagegenius/packages/container/package/obico)

ImageGenius packages the Obico Server application into the container used by
this project. The ImageGenius repository is not the upstream Obico Server
application repository. The Obico entrypoint relies on paths inside that image,
which the automatic tests check before each release.

## Coturn

- **Project and source:** [coturn/coturn](https://github.com/coturn/coturn)
- **Docker image:** [coturn/coturn on Docker Hub](https://hub.docker.com/r/coturn/coturn)

Coturn is used without modification. [obico-turn](https://github.com/DaFr0n/obico-turn) rebuilds the official image
with tests, an example configuration and an Unraid template.

## Unraid

- **Unraid:** [Unraid](https://unraid.net/)
- **Community Applications:** [Community Applications plugin](https://github.com/CommunityApplications/Community-Applications)

The Unraid templates are development exports. They are not claimed
to be official Unraid or Community Applications templates.

## Licensing

Obico Server and Moonraker-Obico identify their projects as licensed under
the GNU Affero General Public License version 3 (AGPL-3.0). The upstream
license text and component-specific attribution notes are provided in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and
[LICENSES/AGPL-3.0.txt](LICENSES/AGPL-3.0.txt).

No ZMOD source or firmware is bundled in this repository.

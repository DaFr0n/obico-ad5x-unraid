# Obico Server (ImageGenius build) with its video relay on a configurable port.
ARG BASE=ghcr.io/imagegenius/obico:latest
FROM ${BASE}
COPY --chmod=755 obico/entrypoint.sh /usr/local/bin/obico-ad5x-entrypoint
ENTRYPOINT ["/usr/local/bin/obico-ad5x-entrypoint"]

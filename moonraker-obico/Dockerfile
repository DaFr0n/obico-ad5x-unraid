# Moonraker-Obico with the edits an AD5X running ZMOD needs.
ARG BASE=ghcr.io/thespaghettidetective/moonraker-obico:latest
FROM ${BASE}
COPY --chmod=755 moonraker-obico/zmod-entrypoint.sh /usr/local/bin/zmod-entrypoint
# Patch now, so that an incompatible upstream change fails the build, not the printer.
RUN zmod-entrypoint --patch-only
ENTRYPOINT ["/usr/local/bin/zmod-entrypoint"]

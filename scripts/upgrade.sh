#!/bin/bash
# Moves an existing 1.x installation to the 2.x startup wrappers.
# Changes only the two patch folders. Does not touch containers, the database,
# turnserver.conf or moonraker-obico.cfg.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APPDATA="${APPDATA:-/mnt/cache/appdata}"
OBICO_PATCH="$APPDATA/obico/turn-patch"
MOON_PATCH="$APPDATA/moonraker-obico/patch"
BACKUP="$APPDATA/obico-ad5x-patch-backup-$(date +%Y%m%d-%H%M%S)"

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: Run this script as root on Unraid."
    exit 1
fi

for DIR in "$OBICO_PATCH" "$MOON_PATCH"; do
    if [ ! -d "$DIR" ]; then
        echo "ERROR: $DIR not found. For a new installation use scripts/install.sh."
        exit 1
    fi
done

for FILE in obico/entrypoint.sh moonraker-obico/zmod-entrypoint.sh; do
    [ -f "$REPO_DIR/$FILE" ] || { echo "ERROR: Package file missing: $FILE"; exit 1; }
done

if command -v docker >/dev/null 2>&1; then
    for C in obico moonraker-obico; do
        if [ "$(docker inspect -f '{{.State.Running}}' "$C" 2>/dev/null)" = true ]; then
            echo "ERROR: Container $C is running. Stop it and back up appdata first (see UPGRADING.md)."
            exit 1
        fi
    done
fi

mkdir -p "$BACKUP/obico" "$BACKUP/moonraker-obico"
cp -a "$OBICO_PATCH" "$BACKUP/obico/"
cp -a "$MOON_PATCH" "$BACKUP/moonraker-obico/"
echo "Old patch files backed up to:"
echo "  $BACKUP"

rm -rf "$OBICO_PATCH/frontend-build"
rm -f "$OBICO_PATCH/settings.py" "$OBICO_PATCH/context_processors.py" \
      "$OBICO_PATCH/octoprint_views.py" "$OBICO_PATCH/turn.py" \
      "$MOON_PATCH/webcam_stream.py" "$MOON_PATCH/janus_config_builder.py"

# cp keeps the existing file in place, which its Docker file mount relies on.
cp -f "$REPO_DIR/obico/entrypoint.sh" "$OBICO_PATCH/entrypoint.sh"
cp -f "$REPO_DIR/moonraker-obico/zmod-entrypoint.sh" "$MOON_PATCH/zmod-entrypoint.sh"
chmod 755 "$OBICO_PATCH/entrypoint.sh" "$MOON_PATCH/zmod-entrypoint.sh"

echo
echo "Wrappers updated. Now update the containers; a restart alone is not enough."
echo "Follow the remaining steps in UPGRADING.md."

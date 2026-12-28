#!/bin/sh
# Applies the AD5X/ZMOD edits to Moonraker-Obico, then starts it as normal.
# Every edit is made in place, so upstream updates to these files are kept.
set -eu

ROOT="${MOONRAKER_OBICO_ROOT:-/opt/moonraker-obico}"
BASE="$ROOT/moonraker_obico"
MOONRAKER_FILE="$BASE/moonraker_conn.py"
WEBCAM_FILE="$BASE/webcam_stream.py"

echo "ZMOD PATCH: Checking moonraker-obico compatibility..."

if [ ! -f "$MOONRAKER_FILE" ]; then
    echo "ZMOD PATCH ERROR: $MOONRAKER_FILE not found."
    exit 1
fi

# Disable automatic API-key acquisition for ZMOD Moonraker.
if grep -q '^[[:space:]]*self\.ensure_api_key()' "$MOONRAKER_FILE"; then
    sed -i 's/^\([[:space:]]*\)self\.ensure_api_key()/\1# ZMOD PATCH: self.ensure_api_key()/' "$MOONRAKER_FILE"
    echo "ZMOD PATCH: Disabled ensure_api_key()."
elif grep -q 'ZMOD PATCH: self\.ensure_api_key()' "$MOONRAKER_FILE"; then
    echo "ZMOD PATCH: ensure_api_key() already disabled."
else
    echo "ZMOD PATCH ERROR: Expected ensure_api_key() call not found."
    exit 1
fi

# Disable X-Api-Key websocket header.
if grep -Fq "header=['X-Api-Key: {}'.format(self.app_config.moonraker.api_key), ]" "$MOONRAKER_FILE"; then
    sed -i "s|header=\['X-Api-Key: {}'.format(self.app_config.moonraker.api_key), \]|header=[]  # ZMOD PATCH: Moonraker API-key auth disabled|" "$MOONRAKER_FILE"
    echo "ZMOD PATCH: Disabled X-Api-Key websocket header."
elif grep -q 'ZMOD PATCH: Moonraker API-key auth disabled' "$MOONRAKER_FILE"; then
    echo "ZMOD PATCH: websocket header already disabled."
else
    echo "ZMOD PATCH ERROR: Expected websocket API-key header not found."
    exit 1
fi

# Raise the MJPEG frame rate. Not essential, so a mismatch only warns.
if grep -q '^[[:space:]]*bandwidth_throttle = 0\.004$' "$WEBCAM_FILE"; then
    sed -i 's/^\([[:space:]]*\)bandwidth_throttle = 0\.004$/\1bandwidth_throttle = 0.0005  # AD5X PATCH/' "$WEBCAM_FILE"
    echo "AD5X PATCH: MJPEG throttle set to 0.0005."
elif grep -q 'bandwidth_throttle = 0\.0005' "$WEBCAM_FILE"; then
    echo "AD5X PATCH: MJPEG throttle already set."
else
    echo "AD5X PATCH WARNING: MJPEG throttle not found; webcam may be slower."
fi

# The relay (TURN) settings come from the server since version 2.2.7.
if ! grep -q "linked_printer.get('relay')" "$WEBCAM_FILE"; then
    echo "AD5X PATCH WARNING: this image cannot use the server's relay. Update to 2.2.7 or later."
fi

echo "ZMOD PATCH: Compatibility patch applied successfully."

[ "${1:-}" = "--patch-only" ] && exit 0

exec "$ROOT/scripts/docker-entrypoint.sh" \
    -c /opt/printer_data/config/moonraker-obico.cfg

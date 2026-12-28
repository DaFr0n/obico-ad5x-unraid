#!/bin/sh
# Points Obico Server's built-in video relay at a Coturn server on a port of
# your choice, then starts the ImageGenius container as normal.
#
# Upstream (backend/lib/relay.py) hardcodes ports 80 and 443. Coturn listens on
# 3478 here because Unraid's web interface normally uses port 80.
#
# RELAY_HOST     Coturn address (falls back to the old TURN_SERVER)
# RELAY_SECRETS  Coturn static-auth-secret (falls back to the old TURN_SECRET)
# RELAY_PORT     Coturn port, default 3478 (falls back to the old TURN_PORT)
set -eu

BASE="${OBICO_BACKEND:-/app/obico/backend}"
INIT="${OBICO_INIT:-/init}"
RELAY_FILE="$BASE/lib/relay.py"
MARK="AD5X PATCH: relay port"

log() { echo "[obico-relay-patch] $*"; }

# Templates from package 1.x set TURN_*; keep them working.
RELAY_HOST="${RELAY_HOST:-${TURN_SERVER:-}}"
RELAY_SECRETS="${RELAY_SECRETS:-${TURN_SECRET:-}}"
RELAY_PORT="${RELAY_PORT:-${TURN_PORT:-3478}}"

# Without a usable relay the server still runs; only remote video is affected.
disable_relay() {
    log "WARNING: $*"
    log "WARNING: starting WITHOUT a video relay. Remote webcam video may not work."
    RELAY_HOST=""
}

if [ -f "$BASE/lib/turn.py" ]; then
    log "WARNING: files from package 1.x are still in this container."
    log "WARNING: recreate the container (Unraid: Force Update), a restart is not enough."
fi

if [ -z "$RELAY_HOST" ]; then
    log "RELAY_HOST is not set; no video relay will be offered."
elif [ -z "$RELAY_SECRETS" ]; then
    disable_relay "RELAY_HOST is set but RELAY_SECRETS is empty."
elif ! echo "$RELAY_PORT" | grep -Eq '^[0-9]{1,5}$'; then
    disable_relay "RELAY_PORT is not a port number."
elif [ ! -f "$RELAY_FILE" ]; then
    disable_relay "this image has no built-in relay support (needs Obico Server 2026.11.26 or later)."
elif [ "$(grep -c "$MARK" "$RELAY_FILE")" -eq 2 ]; then
    log "Relay port already patched."
elif grep -Fq "return [f'turns:{host}:443?transport=tcp', f'turn:{host}:80?transport=udp']" "$RELAY_FILE" &&
     grep -Fq "return [f'turn:{host}:80?transport=tcp']" "$RELAY_FILE"; then
    # Viewers: plain UDP then TCP, because this Coturn setup has no TLS listener.
    sed -i \
        -e "s|return \[f'turns:{host}:443?transport=tcp', f'turn:{host}:80?transport=udp'\]|return [f'turn:{host}:$RELAY_PORT?transport=udp', f'turn:{host}:$RELAY_PORT?transport=tcp']  # $MARK|" \
        -e "s|return \[f'turn:{host}:80?transport=tcp'\]|return [f'turn:{host}:$RELAY_PORT?transport=tcp']  # $MARK|" \
        "$RELAY_FILE"
    log "Relay set to port $RELAY_PORT."
else
    disable_relay "lib/relay.py has changed upstream; this patch needs updating."
fi

export RELAY_HOST RELAY_SECRETS
exec "$INIT"

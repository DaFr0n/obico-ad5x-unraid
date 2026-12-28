#!/bin/sh

PASS=0
WARN=0
FAIL=0

pass() {
    echo "[PASS] $*"
    PASS=$((PASS + 1))
}

warn() {
    echo "[WARN] $*"
    WARN=$((WARN + 1))
}

fail() {
    echo "[FAIL] $*"
    FAIL=$((FAIL + 1))
}

container_running() {
    docker inspect -f '{{.State.Running}}' "$1" 2>/dev/null | grep -qx true
}

echo "Obico AD5X/ZMOD verification"
echo "============================"
echo

if ! command -v docker >/dev/null 2>&1; then
    echo "[FAIL] Docker command not found."
    exit 1
fi

for C in obico moonraker-obico obico-turn; do
    if container_running "$C"; then
        pass "$C is running"
    else
        fail "$C is not running"
    fi
done

echo

if docker exec moonraker-obico \
    grep -q 'ZMOD PATCH: self.ensure_api_key()' \
    /opt/moonraker-obico/moonraker_obico/moonraker_conn.py 2>/dev/null; then
    pass "ZMOD Moonraker API-key acquisition patch active"
else
    fail "ZMOD Moonraker API-key acquisition patch not detected"
fi

if docker exec moonraker-obico \
    grep -q 'ZMOD PATCH: Moonraker API-key auth disabled' \
    /opt/moonraker-obico/moonraker_obico/moonraker_conn.py 2>/dev/null; then
    pass "ZMOD Moonraker WebSocket API-key header patch active"
else
    fail "ZMOD Moonraker WebSocket API-key header patch not detected"
fi

if docker exec moonraker-obico \
    grep -q "linked_printer.get('relay')" \
    /opt/moonraker-obico/moonraker_obico/webcam_stream.py 2>/dev/null; then
    pass "moonraker-obico takes the relay from the server"
else
    fail "moonraker-obico cannot use the server relay; remove --entrypoint from its Extra Parameters and update the image"
fi

if docker exec moonraker-obico \
    grep -q 'bandwidth_throttle = 0.0005' \
    /opt/moonraker-obico/moonraker_obico/webcam_stream.py 2>/dev/null; then
    pass "AD5X MJPEG throttle patch active (0.0005)"
else
    warn "Expected AD5X MJPEG throttle value not detected"
fi

echo

if docker inspect moonraker-obico --format '{{range .Mounts}}{{println .Destination}}{{end}}' 2>/dev/null |
    grep -qx '/opt/printer_data/config'; then
    pass "moonraker-obico config is persistently mounted"
else
    fail "moonraker-obico persistent config mount missing"
fi

if docker inspect moonraker-obico --format '{{range .Mounts}}{{println .Destination}}{{end}}' 2>/dev/null |
    grep -qx '/opt/printer_data/logs'; then
    pass "moonraker-obico logs are persistently mounted"
else
    warn "moonraker-obico persistent logs mount missing"
fi

if docker exec obico test -e /app/obico/backend/lib/turn.py 2>/dev/null; then
    fail "Obico is still running the 1.x patch; remove --entrypoint from its Extra Parameters"
else
    pass "No package 1.x files in the Obico container"
fi

if [ "$(docker exec obico grep -c 'AD5X PATCH: relay port' /app/obico/backend/lib/relay.py 2>/dev/null)" = 2 ]; then
    pass "Obico relay port patch active"
else
    fail "Obico relay port patch not detected; check: docker logs obico"
fi

echo

# TURN_* are the names used by package 1.x; the wrapper still accepts them.
if docker exec obico sh -c \
    'test -n "${RELAY_HOST:-${TURN_SERVER:-}}" && test -n "${RELAY_SECRETS:-${TURN_SECRET:-}}"' \
    2>/dev/null; then
    pass "Obico relay environment configured"
else
    fail "Obico relay environment incomplete"
fi

if docker exec obico sh -c 'test -n "${DJANGO_SECRET_KEY:-}" || test -s /config/.django_secret_key' 2>/dev/null; then
    pass "Obico has its own Django secret key"
else
    fail "Obico has no Django secret key of its own"
fi

if docker exec obico-turn sh -c \
    'test -r /etc/coturn/turnserver.conf' 2>/dev/null; then
    pass "Coturn configuration mounted"
else
    fail "Coturn configuration unavailable"
fi

if docker exec obico-turn grep -Eiq '^[[:space:]]*verbose' /etc/coturn/turnserver.conf 2>/dev/null; then
    fail "Coturn verbose logging is enabled; remove the verbose option from the persistent configuration"
else
    pass "Coturn verbose logging disabled"
fi

echo

# Compare secrets without displaying either secret.
TURN_FILE_SECRET=$(
    docker exec obico-turn sh -c \
    "sed -n 's/^[[:space:]]*static-auth-secret[[:space:]]*=[[:space:]]*//p' /etc/coturn/turnserver.conf | head -n1" \
    2>/dev/null | tr -d '\r\n'
)

OBICO_SECRET=$(
    docker exec obico sh -c 'S="${RELAY_SECRETS:-${TURN_SECRET:-}}"; printf "%s" "${S%%,*}"' 2>/dev/null
)

if [ -n "$TURN_FILE_SECRET" ] && [ -n "$OBICO_SECRET" ]; then
    if [ "$TURN_FILE_SECRET" = "$OBICO_SECRET" ]; then
        pass "Obico and Coturn TURN secrets match"
    else
        fail "Obico and Coturn TURN secrets do not match"
    fi
else
    fail "Unable to obtain TURN secret from one or both containers"
fi

unset TURN_FILE_SECRET
unset OBICO_SECRET

echo

if command -v ss >/dev/null 2>&1; then
    if ss -lntu 2>/dev/null | grep -q ':3478[[:space:]]'; then
        pass "TURN port 3478 is listening"
    else
        fail "TURN port 3478 does not appear to be listening"
    fi
else
    warn "ss command unavailable; TURN listener not checked"
fi

echo
echo "============================"
echo "PASS: $PASS"
echo "WARN: $WARN"
echo "FAIL: $FAIL"

if [ "$FAIL" -gt 0 ]; then
    exit 1
fi

exit 0

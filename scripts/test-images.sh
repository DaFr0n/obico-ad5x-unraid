#!/bin/bash
# Starts the built images with Redis and Coturn and checks that they work
# together. Used by GitHub Actions before anything is published.
#
# usage: test-images.sh OBICO_IMAGE MOONRAKER_IMAGE [OLD_OBICO_IMAGE]
# With OLD_OBICO_IMAGE, the database is first created by package 1.x on that
# image, to check that an existing installation survives the upgrade.
set -euo pipefail

OBICO="$1"; MOON="$2"; OLD="${3:-}"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NET=ad5x-test; TOKEN=ad5xtesttoken; TURN_IP=172.30.55.10
WORK="$(mktemp -d)"
NAMES=(t-obico t-redis t-turn t-moon)

cleanup() {
    local code=$?
    [ "$code" -eq 0 ] || { echo "--- obico log"; docker logs --tail 80 t-obico 2>&1 || true; echo "--- coturn log"; docker logs --tail 60 t-turn 2>&1 || true; }
    docker rm -f "${NAMES[@]}" >/dev/null 2>&1 || true
    docker network rm "$NET" >/dev/null 2>&1 || true
}
trap cleanup EXIT

ok() { echo "[PASS] $*"; }
die() { echo "[FAIL] $*"; exit 1; }
wait_web() {
    for _ in $(seq 120); do
        curl -fsS -o /dev/null http://localhost:3334/accounts/login/ 2>/dev/null && return 0
        sleep 3
    done
    die "Obico did not start"
}
printer_api() { curl -fsS -H "Authorization: Token $TOKEN" http://localhost:3334/api/v1/octo/printer/; }
# Creates or finds the test printer; $1 is the Python of the image.
make_printer() {
    docker exec -w /app/obico/backend t-obico "$1" manage.py shell -c "
from app.models import User, Printer
u = User.objects.filter(is_superuser=True).first() or User.objects.create_superuser('ci@example.com', 'ci-Passw0rd-x')
Printer.objects.create(user=u, name='AD5X test', auth_token='$TOKEN')"
}

docker network create --subnet 172.30.55.0/24 "$NET" >/dev/null
docker run -d --name t-redis --network "$NET" redis:7-alpine >/dev/null
# The files a new installation gets, with real file ownership.
printf '%s\n203.0.113.9\n192.168.1.50\n\ny\n' "$TURN_IP" |
    sudo APPDATA="$WORK/appdata" bash "$REPO_DIR/scripts/install.sh" >/dev/null
SECRET="$(sudo cat "$WORK/appdata/obico-turn/turn-secret.txt")"
sudo chmod 644 "$WORK/appdata/obico-turn/turnserver.conf"   # Unraid runs it the same way, but as a different user here
docker run -d --name t-turn --network "$NET" --ip "$TURN_IP" \
    -v "$WORK/appdata/obico-turn/turnserver.conf:/etc/coturn/turnserver.conf:ro" \
    coturn/coturn:latest -c /etc/coturn/turnserver.conf >/dev/null
sleep 3
[ "$(docker inspect -f '{{.State.Running}}' t-turn)" = true ] || die "Coturn does not start with the installed config"
ok "Coturn starts with turnserver.conf from install.sh"

mkdir -p "$WORK/config"

if [ -n "$OLD" ]; then
    # Package 1.x exactly as it was released.
    mkdir -p "$WORK/config/turn-patch"
    git -C "$REPO_DIR" archive fdf7e5ad754c2cfed00f8309e989ed50b87bf10f obico |
        tar x -C "$WORK/config/turn-patch" --strip-components=1
    docker run -d --name t-obico --network "$NET" -p 3334:3334 -v "$WORK/config:/config" \
        --entrypoint /config/turn-patch/entrypoint.sh \
        -e PUID=99 -e PGID=100 -e REDIS_URL=redis://t-redis:6379 \
        -e TURN_SERVER=t-turn -e TURN_SECRET="$SECRET" -e TURN_PORT=3478 -e TURN_TRANSPORTS=udp,tcp \
        "$OLD" >/dev/null
    wait_web
    make_printer python3.10
    printer_api | jq -e '.printer.turn.server == "t-turn"' >/dev/null || die "1.x baseline is not working"
    ok "package 1.x running with a printer"
    docker rm -f t-obico >/dev/null
fi

# The old variable names are used on purpose: upgraded containers still have them.
docker run -d --name t-obico --network "$NET" -p 3334:3334 -v "$WORK/config:/config" \
    -e PUID=99 -e PGID=100 -e REDIS_URL=redis://t-redis:6379 \
    -e TURN_SERVER=t-turn -e TURN_SECRET="$SECRET" -e TURN_PORT=3478 -e TURN_TRANSPORTS=udp,tcp \
    "$OBICO" >/dev/null
wait_web
ok "Obico starts and serves the sign-in page"

if [ -n "$OLD" ]; then
    printer_api | jq -e '.printer.name == "AD5X test"' >/dev/null || die "printer lost in the upgrade"
    ok "printer and its token survived the upgrade from 1.x"
else
    make_printer /opt/venv/backend/bin/python
fi

RELAY="$(printer_api | jq -c '.printer.relay.ice_servers[] | select(.username)')"
[ "$(jq -r '.urls[0]' <<<"$RELAY")" = "turn:t-turn:3478?transport=udp" ] || die "unexpected relay: $(jq -c .urls <<<"$RELAY")"
ok "server gives the printer the relay on port 3478"

[ "$(docker exec t-obico grep -c '3478?transport' /app/obico/backend/lib/relay.py)" = 2 ] || die "viewer relay not patched"
ok "viewer and printer relay addresses patched"

docker exec -d t-turn turnutils_peer -p 3480
docker exec t-turn turnutils_uclient -u "$(jq -r .username <<<"$RELAY")" -w "$(jq -r .credential <<<"$RELAY")" \
    -e "$TURN_IP" -r 3480 -n 5 -m 1 -p 3478 t-turn >"$WORK/turn.log" 2>&1 || { cat "$WORK/turn.log"; die "Coturn refused the credential"; }
grep -q 'tot_recv_msgs=[1-9]' "$WORK/turn.log" || { cat "$WORK/turn.log"; die "no traffic through the relay"; }
ok "Coturn accepts the server's credential and relays traffic"

docker exec t-obico test -s /config/.django_secret_key || die "no generated secret key"
ok "secret key is kept in /config"

docker restart t-obico >/dev/null; sleep 5; wait_web
printer_api >/dev/null || die "printer API failed after a restart"
ok "Obico survives a restart"

# Moonraker-Obico: all three edits, and the app builds its Janus config from the relay.
docker run --rm --entrypoint /opt/venv/bin/python -e RELAY="$RELAY" -w /tmp "$MOON" -c '
import json, os, pathlib, moonraker_obico, moonraker_obico.app
from moonraker_obico import janus_config_builder as j
d = pathlib.Path(moonraker_obico.__path__[0])
conn = (d / "moonraker_conn.py").read_text(); cam = (d / "webcam_stream.py").read_text()
assert "# ZMOD PATCH: self.ensure_api_key()" in conn and "X-Api-Key: {}" not in conn
assert "bandwidth_throttle = 0.0005" in cam and "bandwidth_throttle = 0.004" not in cam
lines = j.janus_relay_lines({"ice_servers": [json.loads(os.environ["RELAY"])]})
assert "turn_port = 3478" in lines and "turn_type = \"udp\"" in lines, lines
'
ok "Moonraker-Obico edits active and relay accepted"

docker run -d --name t-moon -v "$WORK/appdata/moonraker-obico/config:/opt/printer_data/config" \
    -v "$WORK/appdata/moonraker-obico/logs:/opt/printer_data/logs" "$MOON" >/dev/null
sleep 15
sudo test -s "$WORK/appdata/moonraker-obico/logs/moonraker-obico.log" ||
    { docker logs t-moon; die "Moonraker-Obico cannot use the installed config"; }
[ "$(docker inspect -f '{{.State.Running}}' t-moon)" = true ] || { docker logs t-moon; die "Moonraker-Obico stopped"; }
ok "Moonraker-Obico starts with the files from install.sh"

echo "All checks passed."

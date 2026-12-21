#!/usr/bin/env bash
# Exercise the same foreground command as the Home Manager unit without touching a user's Pi.
set -euo pipefail
pi=${1:-./result/bin/pi-roam}
port=${TEST_PORT:-19001}
home=$(mktemp -d)
export HOME="$home"
unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME XDG_CACHE_HOME

"$pi" server --port "$port" >"$home/server.log" 2>&1 &
pid=$!
cleanup() {
  kill "$pid" 2>/dev/null || true
  wait "$pid" || true
  rm -rf "$home"
}
trap cleanup EXIT

for _ in {1..60}; do
  if ! kill -0 "$pid" 2>/dev/null; then
    echo 'Pi Roam exited before it served a page.' >&2
    exit 1
  fi
  if curl --noproxy '*' -fs --max-time 2 "http://localhost:$port/" -o "$home/page"; then
    "$pi" status >"$home/status"
    grep -Eq "^ *port +$port$" "$home/status"
    test -s "$home/page"
    exit 0
  fi
  sleep 1
done
echo 'Timed out waiting for Pi Roam.' >&2
exit 1

#!/usr/bin/env bash
# Pulls the latest relay.js from the repo; restarts the service only if it changed and parses.
set -euo pipefail
SRC="https://raw.githubusercontent.com/artn95/manda/claude/project-thread-tpxq48/server/relay.js"
DIR=/opt/mandavoshka
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT
curl -fsSL -H 'Cache-Control: no-cache' "$SRC?t=$(date +%s)" -o "$TMP" || exit 0
[ -s "$TMP" ] || exit 0
if ! cmp -s "$TMP" "$DIR/relay.js"; then
  if node --check "$TMP"; then
    cp "$TMP" "$DIR/relay.js"; chmod 644 "$DIR/relay.js"
    systemctl restart mandavoshka
    echo "relay updated and restarted"
  fi
fi

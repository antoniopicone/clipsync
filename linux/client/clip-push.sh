#!/usr/bin/env bash
# Pushes the current Wayland clipboard content to the ClipSync server
# Usage: clip-push.sh
# Bind this to a GNOME custom keyboard shortcut.

set -euo pipefail

CLIPSYNC_ENV="${CLIPSYNC_ENV:-$HOME/.config/clipsync/env}"
# shellcheck disable=SC1090
[ -f "$CLIPSYNC_ENV" ] && source "$CLIPSYNC_ENV"

: "${CLIPSYNC_HOST:?CLIPSYNC_HOST not set (see install.sh)}"
: "${CLIPSYNC_TOKEN:?CLIPSYNC_TOKEN not set (see install.sh)}"
CLIPSYNC_PORT="${CLIPSYNC_PORT:-443}"

if [ "$CLIPSYNC_PORT" = "443" ]; then
  CLIPSYNC_URL="https://${CLIPSYNC_HOST}/clip"
else
  CLIPSYNC_URL="http://${CLIPSYNC_HOST}:${CLIPSYNC_PORT}/clip"
fi

TEXT="$(wl-paste --primary --no-newline)"

curl -s -X POST "$CLIPSYNC_URL" \
  -H "Authorization: Bearer $CLIPSYNC_TOKEN" \
  -H "Content-Type: application/json" \
  -d "$(jq -n --arg t "$TEXT" --arg s "$(hostname)" '{text: $t, source: $s}')" \
  > /dev/null

PREVIEW="$TEXT"
if [ "${#PREVIEW}" -gt 60 ]; then
  PREVIEW="${PREVIEW:0:60}..."
fi

notify-send -i edit-copy "ClipSync" "Copied \"$PREVIEW\" to the shared clipboard" 2>/dev/null || true

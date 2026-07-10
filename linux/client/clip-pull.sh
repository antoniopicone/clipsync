#!/usr/bin/env bash
# Pulls the last clipboard content from the ClipSync server into the local Wayland clipboard
# Usage: clip-pull.sh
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

TEXT="$(curl -s "$CLIPSYNC_URL" \
  -H "Authorization: Bearer $CLIPSYNC_TOKEN" | jq -r '.text')"

printf '%s' "$TEXT" | wl-copy --primary
printf '%s' "$TEXT" | wl-copy

PREVIEW="${TEXT:0:200}"
notify-send -i edit-paste "ClipSync" "Copied \"$PREVIEW\" from the shared clipboard" 2>/dev/null || true

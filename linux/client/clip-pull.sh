#!/usr/bin/env bash
# Pulls the last clipboard content (text, image, or file) from the ClipSync
# server into the local Wayland clipboard.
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

notify() {
  notify-send -i "$1" "ClipSync" "$2" 2>/dev/null || true
}

META="$(curl -s "$CLIPSYNC_URL" -H "Authorization: Bearer $CLIPSYNC_TOKEN")"
KIND="$(echo "$META" | jq -r '.kind // "text"')"

if [ "$KIND" = "file" ]; then
  FILENAME="$(echo "$META" | jq -r '.filename // "clipboard-file"')"
  CONTENT_TYPE="$(echo "$META" | jq -r '.content_type // "application/octet-stream"')"

  DEST_DIR="${CLIPSYNC_DOWNLOAD_DIR:-$HOME/Downloads/ClipSync}"
  mkdir -p "$DEST_DIR"
  DEST_PATH="${DEST_DIR}/${FILENAME}"

  curl -s "${CLIPSYNC_URL}/file" \
    -H "Authorization: Bearer $CLIPSYNC_TOKEN" \
    -o "$DEST_PATH"

  if [[ "$CONTENT_TYPE" == image/* ]]; then
    wl-copy -t "$CONTENT_TYPE" < "$DEST_PATH"
    notify emblem-photos "Pulled image \"$FILENAME\" — paste with Ctrl+V (also saved to $DEST_PATH)"
  else
    printf 'file://%s' "$DEST_PATH" | wl-copy -t text/uri-list
    notify edit-paste "Pulled \"$FILENAME\" — paste into a file manager, or find it at $DEST_PATH"
  fi
  exit 0
fi

TEXT="$(echo "$META" | jq -r '.text // ""')"

printf '%s' "$TEXT" | wl-copy --primary
printf '%s' "$TEXT" | wl-copy

PREVIEW="${TEXT:0:200}"
notify edit-paste "Copied \"$PREVIEW\" from the shared clipboard"

#!/usr/bin/env bash
# Pushes the current Wayland clipboard content (text, image, or file) to the ClipSync server.
# Usage: clip-push.sh
# Bind this to a GNOME custom keyboard shortcut.
#
# Priority: primary selection text (mouse selection) first, for the classic
# select-then-push workflow; otherwise falls back to whatever was last
# Ctrl+C'd into the regular clipboard — file(s) from a file manager, an
# image, or plain text.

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

SOURCE="$(hostname)"

notify() {
  notify-send -i "$1" "ClipSync" "$2" 2>/dev/null || true
}

urldecode() {
  local data="${1//+/ }"
  printf '%b' "${data//%/\\x}"
}

push_text() {
  local text="$1"
  curl -s -X POST "$CLIPSYNC_URL" \
    -H "Authorization: Bearer $CLIPSYNC_TOKEN" \
    -H "Content-Type: application/json" \
    -d "$(jq -n --arg t "$text" --arg s "$SOURCE" '{text: $t, source: $s}')" \
    > /dev/null

  local preview="$text"
  if [ "${#preview}" -gt 60 ]; then
    preview="${preview:0:60}..."
  fi
  notify edit-copy "Copied \"$preview\" to the shared clipboard"
}

# Uploads a local file path as-is.
push_file_path() {
  local path="$1" mime="$2"
  curl -s -X POST "${CLIPSYNC_URL}/file" \
    -H "Authorization: Bearer $CLIPSYNC_TOKEN" \
    -F "file=@${path};type=${mime}" \
    -F "source=${SOURCE}" \
    > /dev/null
  notify edit-copy "Copied \"$(basename "$path")\" to the shared clipboard"
}

# Uploads raw bytes from stdin (e.g. an image pulled straight out of the clipboard).
push_stdin() {
  local filename="$1" mime="$2"
  curl -s -X POST "${CLIPSYNC_URL}/file" \
    -H "Authorization: Bearer $CLIPSYNC_TOKEN" \
    -F "file=@-;filename=${filename};type=${mime}" \
    -F "source=${SOURCE}" \
    > /dev/null
  notify edit-copy "Copied \"$filename\" to the shared clipboard"
}

# 1) Primary selection (mouse selection) — text only, matches the classic workflow.
if wl-paste --primary --list-types 2>/dev/null | grep -qx 'text/plain'; then
  TEXT="$(wl-paste --primary --no-newline 2>/dev/null || true)"
  if [ -n "$TEXT" ]; then
    push_text "$TEXT"
    exit 0
  fi
fi

# 2) Regular clipboard (Ctrl+C) — files, images, or text.
TYPES="$(wl-paste --list-types 2>/dev/null || true)"

if echo "$TYPES" | grep -qx 'text/uri-list'; then
  URI_LIST="$(wl-paste -t text/uri-list --no-newline 2>/dev/null || true)"
  FIRST_URI="$(echo "$URI_LIST" | grep -m1 '^file://' || true)"
  if [ -n "$FIRST_URI" ]; then
    FILE_PATH="$(urldecode "${FIRST_URI#file://}")"
    if [ -f "$FILE_PATH" ]; then
      MIME="$(file --mime-type -b "$FILE_PATH" 2>/dev/null || echo application/octet-stream)"
      push_file_path "$FILE_PATH" "$MIME"
      exit 0
    fi
  fi
fi

IMAGE_MIME="$(echo "$TYPES" | grep -m1 '^image/' || true)"
if [ -n "$IMAGE_MIME" ]; then
  EXT="${IMAGE_MIME#image/}"
  case "$EXT" in
    jpeg) EXT="jpg" ;;
    svg+xml) EXT="svg" ;;
  esac
  wl-paste -t "$IMAGE_MIME" | push_stdin "clipboard.${EXT}" "$IMAGE_MIME"
  exit 0
fi

if echo "$TYPES" | grep -qx 'text/plain'; then
  TEXT="$(wl-paste --no-newline 2>/dev/null || true)"
  if [ -n "$TEXT" ]; then
    push_text "$TEXT"
    exit 0
  fi
fi

notify dialog-warning "Nothing to push (clipboard is empty or of an unsupported type)"
exit 1

#!/usr/bin/env bash
# ClipSync — guided installer (server and/or client)
# Usage: ./install.sh
# Or, without a local checkout: bash -c "$(curl -fsSL https://raw.githubusercontent.com/antoniopicone/clipsync/main/install.sh)"

set -uo pipefail

REPO_ARCHIVE_URL="${CLIPSYNC_REPO_ARCHIVE:-https://github.com/antoniopicone/clipsync/archive/refs/heads/main.tar.gz}"

bold() { printf '\033[1m%s\033[0m\n' "$1"; }
err()  { printf '\033[31m%s\033[0m\n' "$1" >&2; }
ok()   { printf '\033[32m%s\033[0m\n' "$1"; }

# Prompts must read from the controlling terminal explicitly: when this script
# is run as `curl ... | bash`, stdin is the downloaded script itself, not the
# user's keyboard, so a plain `read` would see EOF on every prompt. `-r /dev/tty`
# only checks file permissions, not whether a controlling terminal actually
# exists, so we test by really trying to open it.
have_tty() {
  ( exec 3</dev/tty ) 2>/dev/null
}

ask() {
  local prompt="$1" reply=""
  if have_tty; then
    read -r -p "$prompt" reply < /dev/tty
  else
    read -r -p "$prompt" reply
  fi
  printf '%s' "$reply"
}

confirm() {
  local prompt="$1" reply=""
  if have_tty; then
    read -r -p "$prompt [y/N] " reply < /dev/tty
  else
    read -r -p "$prompt [y/N] " reply
  fi
  [[ "$reply" =~ ^[yY] ]]
}

for dep in curl jq openssl tar; do
  if ! command -v "$dep" >/dev/null 2>&1; then
    err "Required command missing: $dep"
    exit 1
  fi
done

# Locate server/ and client/ next to this script (local checkout). If they
# aren't there — e.g. this was run as `curl ... | bash`, with no local
# checkout — download and extract the repo into a temp dir instead.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-.}")" 2>/dev/null && pwd || true)"

if [ -n "$SCRIPT_DIR" ] && [ -d "$SCRIPT_DIR/server" ] && [ -d "$SCRIPT_DIR/client" ]; then
  SERVER_SRC="$SCRIPT_DIR/server"
  CLIENT_SRC="$SCRIPT_DIR/client"
else
  echo "No local checkout found next to this script, downloading ClipSync sources..."
  TMP_CHECKOUT="$(mktemp -d)"
  trap 'rm -rf "$TMP_CHECKOUT"' EXIT
  if ! curl -fsSL "$REPO_ARCHIVE_URL" | tar -xz -C "$TMP_CHECKOUT" --strip-components=1; then
    err "Could not download ClipSync sources from $REPO_ARCHIVE_URL"
    exit 1
  fi
  SERVER_SRC="$TMP_CHECKOUT/server"
  CLIENT_SRC="$TMP_CHECKOUT/client"
fi

SERVER_HOST=""
SERVER_PORT=""
SERVER_TOKEN=""
SERVER_INSTALLED=0

install_server() {
  bold "== Server installation =="
  if ! confirm "Do you want to install the server on this machine?"; then
    return 0
  fi

  if ! command -v docker >/dev/null 2>&1 || ! docker compose version >/dev/null 2>&1; then
    err "Docker (with the compose plugin) not found."
    echo "Install Docker Engine + compose plugin: https://docs.docker.com/engine/install/"
    exit 1
  fi
  if ! command -v tailscale >/dev/null 2>&1; then
    err "Tailscale not found."
    echo "Install Tailscale: https://tailscale.com/download"
    exit 1
  fi

  local ts_json ts_host
  if ! ts_json="$(tailscale status --json 2>/dev/null)"; then
    err "Could not read Tailscale status. Is it connected? (tailscale up)"
    exit 1
  fi
  ts_host="$(printf '%s' "$ts_json" | jq -r '.Self.DNSName // empty' | sed 's/\.$//')"
  if [ -z "$ts_host" ]; then
    err "Could not determine this machine's Tailscale hostname."
    exit 1
  fi
  ok "Tailscale hostname detected: $ts_host"

  local rel_path target
  while true; do
    rel_path="$(ask "Path relative to your home directory where the server should be installed (e.g. clipsync-server): ")"
    rel_path="${rel_path%/}"
    if [ -z "$rel_path" ] || [[ "$rel_path" == *".."* ]] || [[ "$rel_path" == /* ]]; then
      err "Invalid path: it must be relative to your home directory and not contain '..'."
      continue
    fi
    break
  done
  target="$HOME/$rel_path"

  local port
  while true; do
    port="$(ask "Choose a port for the server (suggested range 20000-40000): ")"
    if ! [[ "$port" =~ ^[0-9]+$ ]] || [ "$port" -lt 1024 ] || [ "$port" -gt 65535 ]; then
      err "Invalid port, enter a number between 1024 and 65535."
      continue
    fi
    if (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null; then
      exec 3<&- 3>&-
      err "Port $port seems to already be in use on this machine, choose another one."
      continue
    fi
    break
  done

  local token
  if confirm "Do you want to auto-generate a secure token (openssl rand -hex 32)?"; then
    token="$(openssl rand -hex 32)"
    ok "Token generated."
  else
    while true; do
      token="$(ask "Enter the token to use (no spaces): ")"
      if [ -z "$token" ] || [[ "$token" == *" "* ]]; then
        err "The token cannot be empty or contain spaces, try again."
        continue
      fi
      break
    done
  fi

  local url="http://${ts_host}:${port}"
  echo
  bold "Server installation summary:"
  echo "  Directory:        $target"
  echo "  Tailscale host:   $ts_host"
  echo "  Port:             $port"
  echo "  Server URL:       $url"
  echo "  Token:            $token"
  echo
  if ! confirm "Confirm copying the files to '$target' and starting the service?"; then
    echo "Server installation cancelled."
    return 0
  fi

  mkdir -p "$target"
  cp -r "$SERVER_SRC"/. "$target"/
  cat > "$target/.env" <<EOF
CLIPSYNC_TOKEN=$token
CLIPSYNC_DOMAIN=$ts_host
CLIPSYNC_PORT=$port
EOF
  ok "Files copied to $target"

  # Variables are passed explicitly on the command line (not just written to .env):
  # a CLIPSYNC_TOKEN already exported in the user's shell would otherwise take
  # precedence over the .env file and start the server with a different token
  # than the one just generated and shown above.
  if ! (cd "$target" && CLIPSYNC_TOKEN="$token" CLIPSYNC_DOMAIN="$ts_host" CLIPSYNC_PORT="$port" \
      docker compose -f docker-compose.yml -f docker-compose.tailscale.yml up -d --build); then
    err "'docker compose up' failed."
    exit 1
  fi

  echo "Waiting for the service to start..."
  sleep 2

  local health
  health="$(curl -s -m 5 "http://127.0.0.1:${port}/health" || true)"
  if [ "$health" != '{"ok":true}' ]; then
    err "Health check failed at http://127.0.0.1:${port}/health (response: '$health')."
    exit 1
  fi
  ok "Server is up at $url (health check OK)"

  SERVER_HOST="$ts_host"
  SERVER_PORT="$port"
  SERVER_TOKEN="$token"
  SERVER_INSTALLED=1
}

install_client() {
  bold "== Client installation =="
  if ! confirm "Do you want to install the copy/paste client on this machine?"; then
    return 0
  fi

  local host port token

  if [ "$SERVER_INSTALLED" -eq 1 ]; then
    host="$SERVER_HOST"; port="$SERVER_PORT"; token="$SERVER_TOKEN"
    echo "Using the host/port/token from the server installed in this session."
  else
    host="$(ask "ClipSync server host (e.g. mypc.tailxxxx.ts.net or clip.anto.sh): ")"
    port="$(ask "Server port (443 if using a domain with https, otherwise the custom port): ")"
    token="$(ask "Token: ")"

    local check_url
    if [ "$port" = "443" ]; then
      check_url="https://${host}/health"
    else
      check_url="http://${host}:${port}/health"
    fi
    echo "Checking reachability of $check_url ..."
    local health
    health="$(curl -s -m 5 "$check_url" || true)"
    if [ "$health" != '{"ok":true}' ]; then
      err "The server did not respond correctly at $check_url (response: '$health')."
      exit 1
    fi
    ok "Server reachable and healthy."
  fi

  echo
  bold "The following variables will be set in ~/.bashrc or ~/.zshrc:"
  echo "  CLIPSYNC_HOST=$host"
  echo "  CLIPSYNC_PORT=$port"
  echo "  CLIPSYNC_TOKEN=$token"
  echo "and clip-push.sh / clip-pull.sh will be copied to ~/.local/bin/"
  echo
  if ! confirm "Confirm?"; then
    echo "Client installation cancelled."
    return 0
  fi

  mkdir -p "$HOME/.local/bin"
  cp "$CLIENT_SRC/clip-push.sh" "$CLIENT_SRC/clip-pull.sh" "$HOME/.local/bin/"
  chmod +x "$HOME/.local/bin/clip-push.sh" "$HOME/.local/bin/clip-pull.sh"

  local profile="$HOME/.bashrc"
  case "${SHELL:-}" in
    */zsh) profile="$HOME/.zshrc" ;;
  esac

  {
    echo ""
    echo "# ClipSync"
    echo "export CLIPSYNC_HOST=\"$host\""
    echo "export CLIPSYNC_PORT=\"$port\""
    echo "export CLIPSYNC_TOKEN=\"$token\""
  } >> "$profile"

  ok "Client installed in ~/.local/bin, variables added to $profile"
  echo "Open a new shell (or run 'source $profile') before using clip-push.sh / clip-pull.sh."
  echo "Remember to set up GNOME keyboard shortcuts pointing to ~/.local/bin/clip-push.sh and clip-pull.sh."
}

bold "ClipSync — guided installation"
install_server
install_client
ok "Done."

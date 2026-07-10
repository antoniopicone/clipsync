# ClipSync

Minimal self-hosted shared clipboard, exposed either through your own domain (Traefik + Cloudflare) or directly via Tailscale on a port of your choice.

- **Server**: runs anywhere you can run a Docker container and join it to your Tailscale network — any PC, laptop, or small home server.
- **Client**: works on anything that can run a shell script or a quick on-device automation — a PC/Mac via a bash script, a phone via an automation app (Shortcuts on iPhone, Tasker or Automate on Android). It's just a plain HTTP GET/POST with a bearer token, so any platform that can make an HTTP request can act as a client.

It's not automatic background sync (mobile OSes don't allow that for third-party apps): it's a manual "push/pull" via a keyboard shortcut or script on one device and a Shortcut/quick automation on the other. In practice one extra tap/shortcut, but zero third-party cloud.

## Security

ClipSync is designed to be safe by default for personal use, with three independent layers:

- **Private network**: in the default (Tailscale) mode the server is never exposed on the public internet — it's only reachable from devices already authenticated on your own Tailscale tailnet, over WireGuard-encrypted connections.
- **Encrypted transport**: HTTPS end-to-end in custom-domain mode (Traefik + Cloudflare-issued certificate); in Tailscale mode, traffic is already encrypted by the Tailscale tunnel itself.
- **Bearer token**: every request also requires a secret token that you choose (or auto-generate with `openssl rand -hex 32`) — a second, independent check even if the network layer were somehow bypassed.

No data ever passes through a third-party cloud service.

## Project structure

- [server/](server/) — the FastAPI service (shared clipboard) and its docker-compose
- [client/](client/) — `clip-push.sh` and `clip-pull.sh`, a reference client implementation for Linux/Wayland
- [ios/](ios/) — reference client instructions for iOS Shortcuts (the same HTTP calls work with Tasker/Automate on Android, or any other automation tool)
- [install.sh](install.sh) — guided installation of server and/or client

## Guided installation (recommended)

Without cloning the repo first:

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/antoniopicone/clipsync/main/install.sh)"
```

Or, from a local clone:

```bash
./install.sh
```

The script interactively asks whether to install the server, the client, or both, and configures everything itself (token, domain/host, port). If it's not running from a local checkout, it automatically downloads the `server/`/`client/` sources into a temporary directory first.

Use `bash -c "$(curl ...)"` rather than `curl ... | bash`: the script asks interactive questions, and piping straight into `bash` would feed it the script itself as stdin, leaving no input stream for your answers. The `bash -c "$(curl ...)"` form downloads the script into a variable first, so your terminal's stdin stays free for the prompts.

See the sections below for details on what it does and for manual installation.

## 1. Server

Two modes, selected by which override file you add to the base `docker-compose.yml`:

**a) Custom domain (Traefik + Cloudflare)** — the "as before" mode: the service is reached via a public domain (e.g. `clip.anto.sh`), with TLS handled by an existing external Traefik and the Cloudflare certresolver.

```bash
cd server
cp .env.example .env
# set CLIPSYNC_TOKEN (e.g. openssl rand -hex 32) and CLIPSYNC_DOMAIN (e.g. clip.anto.sh)
docker compose -f docker-compose.yml -f docker-compose.traefik.yml up -d --build
```

Adapt if needed in `docker-compose.traefik.yml`: the name of Traefik's external Docker network (if not called `traefik`) and the `certresolver` name (if different from `cloudflare`).

Verify: `curl https://<CLIPSYNC_DOMAIN>/health` should respond `{"ok":true}`.

**b) Default network + Tailscale** — no reverse proxy: the service is exposed directly on the host on a port of your choice, reachable via the machine's Tailscale hostname (e.g. `yuno.tailxxxx.ts.net`).

```bash
cd server
cp .env.example .env
# set CLIPSYNC_TOKEN, CLIPSYNC_DOMAIN (tailscale hostname) and CLIPSYNC_PORT
docker compose -f docker-compose.yml -f docker-compose.tailscale.yml up -d --build
```

Verify: `curl http://<tailscale-host>:<port>/health` should respond `{"ok":true}`.

> **Warning**: if you already have a `CLIPSYNC_TOKEN` exported in your shell (e.g. from a previous manual setup), it takes precedence over the value in the `.env` file and `docker compose` will use it instead of the one you just set. Before running `docker compose up`, run `unset CLIPSYNC_TOKEN` or prefix the command with `CLIPSYNC_TOKEN=<your-token>` explicitly.

## 2. PC/Mac client (bash script)

The reference implementation in `client/` targets Linux/Wayland (`wl-copy`/`wl-paste`); any other PC/Mac can act as a client the same way, by adapting the clipboard commands to the local OS (e.g. `pbcopy`/`pbpaste` on macOS, `xclip`/`xsel` on X11, `Get-Clipboard`/`Set-Clipboard` on Windows) and calling the same `/clip` endpoint with `curl`.

Copy `client/clip-push.sh` and `client/clip-pull.sh` to `~/.local/bin/`, then write the 3 required variables to `~/.config/clipsync/env` (sourced automatically by both scripts):

```bash
mkdir -p ~/.config/clipsync
cat > ~/.config/clipsync/env <<'EOF'
export CLIPSYNC_HOST="clip.anto.sh"   # or the tailscale host
export CLIPSYNC_PORT="443"            # 443 = https, otherwise http on that port
export CLIPSYNC_TOKEN="<your-token>"
EOF
```

`clip-push.sh` copies from the current **selection** (`wl-paste --primary`); `clip-pull.sh` writes the pulled text to both the selection and the regular clipboard, so it's available for both middle-click paste and `Ctrl+V`.

Requires `jq` and `wl-clipboard` (likely already present). Then in **GNOME Settings → Keyboard → Custom Shortcuts**:
- Command: `~/.local/bin/clip-push.sh` → shortcut like `Super+Shift+C`
- Command: `~/.local/bin/clip-pull.sh` → shortcut like `Super+Shift+V`

## 3. Phone client (Shortcuts / Tasker / Automate)

See [ios/README.md](ios/README.md) for step-by-step instructions using iOS Shortcuts. The same two HTTP calls (`POST`/`GET` on `/clip` with a `Authorization: Bearer <token>` header) can be built with Tasker or Automate on Android, or any other automation app that can make an HTTP request.

## Known limitations

- Text only (no images/files, to keep things simple).
- No history: every push overwrites the previous one.
- No push-based sync to mobile clients: you have to trigger the pull shortcut yourself (mobile OSes don't allow background polling for non-system apps).

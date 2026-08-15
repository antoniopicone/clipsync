# ClipSync

Minimal self-hosted shared clipboard, exposed either through your own domain (Traefik + Cloudflare) or directly via Tailscale on a port of your choice.

- **Server**: runs anywhere you can run a Docker container and join it to your Tailscale network — any PC, laptop, or small home server.
- **Client**: works on anything that can run a shell script or a quick on-device automation — Linux via a bash script, Apple devices (iPhone/iPad/Mac) via the same Shortcuts, Android via Tasker (or Automate/MacroDroid). It's just a plain HTTP GET/POST (or multipart upload, for images/files) with a bearer token, so any platform that can make an HTTP request can act as a client.

It's not automatic background sync (mobile OSes don't allow that for third-party apps): it's a manual "push/pull" via a keyboard shortcut or script on one device and a Shortcut/quick automation on the other. In practice one extra tap/shortcut, but zero third-party cloud.

## Security

ClipSync is designed to be safe by default for personal use, with three independent layers:

- **Private network**: in the default (Tailscale) mode the server is never exposed on the public internet — it's only reachable from devices already authenticated on your own Tailscale tailnet, over WireGuard-encrypted connections.
- **Encrypted transport**: HTTPS end-to-end in custom-domain mode (Traefik + Cloudflare-issued certificate); in Tailscale mode, traffic is already encrypted by the Tailscale tunnel itself.
- **Bearer token**: every request also requires a secret token that you choose (or auto-generate with `openssl rand -hex 32`) — a second, independent check even if the network layer were somehow bypassed.

No data ever passes through a third-party cloud service.

## Project structure

- [linux/server/](linux/server/) — the FastAPI service (shared clipboard) and its docker-compose (runs on any Linux host with Docker)
- [linux/client/](linux/client/) — `clip-push.sh` / `clip-pull.sh` reference bash client for Linux/Wayland (`wl-copy`/`wl-paste`)
- [apple/](apple/) — Shortcuts client covering iPhone, iPad, and Mac (same Shortcuts, universal since macOS Monterey), including Share Sheet integration
- [android/](android/) — Tasker client (Tasks + Profiles) covering push/pull of text, images, and files, including Share Sheet integration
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

The script interactively asks whether to install the server, the client, or both, and configures everything itself (token, domain/host, port). If it's not running from a local checkout, it automatically downloads the `linux/server/`/`linux/client/` sources into a temporary directory first.

Use `bash -c "$(curl ...)"` rather than `curl ... | bash`: the script asks interactive questions, and piping straight into `bash` would feed it the script itself as stdin, leaving no input stream for your answers. The `bash -c "$(curl ...)"` form downloads the script into a variable first, so your terminal's stdin stays free for the prompts.

See the sections below for details on what it does and for manual installation.

## 1. Server

Two modes, selected by which override file you add to the base `docker-compose.yml`:

**a) Custom domain (Traefik + Cloudflare)** — the "as before" mode: the service is reached via a public domain (e.g. `clip.anto.sh`), with TLS handled by an existing external Traefik and the Cloudflare certresolver.

```bash
cd linux/server
cp .env.example .env
# set CLIPSYNC_TOKEN (e.g. openssl rand -hex 32) and CLIPSYNC_DOMAIN (e.g. clip.anto.sh)
docker compose -f docker-compose.yml -f docker-compose.traefik.yml up -d --build
```

Adapt if needed in `docker-compose.traefik.yml`: the name of Traefik's external Docker network (if not called `traefik`) and the `certresolver` name (if different from `cloudflare`).

Verify: `curl https://<CLIPSYNC_DOMAIN>/health` should respond `{"ok":true}`.

**b) Default network + Tailscale** — no reverse proxy: the service is exposed directly on the host on a port of your choice, reachable via the machine's Tailscale hostname (e.g. `yuno.tailxxxx.ts.net`).

```bash
cd linux/server
cp .env.example .env
# set CLIPSYNC_TOKEN, CLIPSYNC_DOMAIN (tailscale hostname) and CLIPSYNC_PORT
docker compose -f docker-compose.yml -f docker-compose.tailscale.yml up -d --build
```

Verify: `curl http://<tailscale-host>:<port>/health` should respond `{"ok":true}`.

> **Warning**: if you already have a `CLIPSYNC_TOKEN` exported in your shell (e.g. from a previous manual setup), it takes precedence over the value in the `.env` file and `docker compose` will use it instead of the one you just set. Before running `docker compose up`, run `unset CLIPSYNC_TOKEN` or prefix the command with `CLIPSYNC_TOKEN=<your-token>` explicitly.

## 2. Linux client (bash script)

Reference implementation in `linux/client/`, using `wl-copy`/`wl-paste` (Wayland). Can act as a template for other X11/Windows setups — e.g. `xclip`/`xsel`, `Get-Clipboard`/`Set-Clipboard` — by adapting the clipboard commands and calling the same `/clip` endpoint with `curl`.

Copy the two scripts to `~/.local/bin/`, then write the 3 required variables to `~/.config/clipsync/env` (sourced automatically by both scripts):

```bash
mkdir -p ~/.config/clipsync
cat > ~/.config/clipsync/env <<'EOF'
export CLIPSYNC_HOST="clip.anto.sh"   # or the tailscale host
export CLIPSYNC_PORT="443"            # 443 = https, otherwise http on that port
export CLIPSYNC_TOKEN="<your-token>"
EOF
```

`clip-push.sh` pushes the current mouse **selection** (`wl-paste --primary`) if it's text; otherwise it falls back to the regular clipboard (`Ctrl+C`), which can be text, an image, or a file copied from a file manager. `clip-pull.sh` writes pulled text to both the selection and the regular clipboard (so it's available for both middle-click paste and `Ctrl+V`); pulled images/files are written to `~/Downloads/ClipSync/` and placed on the clipboard so they can be pasted (`Ctrl+V`) into an app or file manager. Requires `jq`, `wl-clipboard`, and (optionally, for MIME-type detection on file copies) `file`. Then in **GNOME Settings → Keyboard → Custom Shortcuts**:
- Command: `~/.local/bin/clip-push.sh` → shortcut like `Super+Shift+C`
- Command: `~/.local/bin/clip-pull.sh` → shortcut like `Super+Shift+V`

## 3. Apple client — iPhone, iPad, Mac (Shortcuts)

See [apple/README.md](apple/README.md) for step-by-step instructions. It's a pair of Shortcuts (plus an optional second pair for images/files) that runs unmodified on iPhone, iPad, and Mac (Shortcuts.app is universal since macOS Monterey) — no separate bash script or Automator setup needed on Mac. Both pairs also plug into the system **Share Sheet**, so you can send a selection, photo, or file straight from another app without going through the clipboard first.

## 4. Android client (Tasker)

See [android/README.md](android/README.md) for step-by-step instructions. Tasker Tasks cover push/pull of text, images, and files against the same `/clip` and `/clip/file` endpoints, plus a Share Sheet equivalent via Tasker's "Intent Received" Profiles. Automate, MacroDroid, or any other Android automation app that can make an HTTP request and read the clipboard/a file can be wired up the same way.

The same HTTP calls power every client: `POST`/`GET` on `/clip` (JSON) for text, `POST`/`GET` on `/clip/file` (multipart) for images and files, both with an `Authorization: Bearer <token>` header.

## Known limitations

- Text, images, and single files are supported; copying/sharing multiple files at once only pushes the last one processed.
- Uploads are capped at 25MB by default (`CLIPSYNC_MAX_FILE_MB` in `.env`).
- No history: every push overwrites the previous one, whatever its kind (text/image/file).
- No push-based sync to mobile clients: you have to trigger the pull shortcut/Task yourself (mobile OSes don't allow background polling for non-system apps).
- Android 10+ restricts background clipboard reads: the Tasker client needs its Accessibility Service permission enabled for text push to work outside the Share Sheet flow (see [android/README.md](android/README.md)).

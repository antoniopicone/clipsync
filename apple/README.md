# ClipSync — mobile client (iOS Shortcuts example)

Any device that can make an HTTP request with a custom header can act as a client — this page walks through one concrete example, iOS Shortcuts. The same two calls (`POST`/`GET` on `/clip` with a `Bearer` token) map directly onto Tasker or Automate on Android, or any other phone automation app.

## Ready-made Shortcuts (recommended)

Tap to add these directly to the Shortcuts app — no manual setup needed:

- **[Copy to clipsync](https://www.icloud.com/shortcuts/a1c3ab1a949344ba987b14dfcfd0825a)** (push)
- **[Paste from clipsync](https://www.icloud.com/shortcuts/ae71c2f0135b424f9416120606a69156)** (pull)

The first time you add each one, it will ask two questions:
- **ClipSync server URL** — the base URL, e.g. `https://clip.anto.sh` or `http://<tailscale-host>:<port>` (also printed at the end of the server installation, or ask whoever installed the server)
- **ClipSync token** — the shared token (`CLIPSYNC_TOKEN`), without the `Bearer ` prefix

Your answers are baked into your personal copy of the Shortcut — you won't be asked again on subsequent runs. If you ever need to change host or token, delete the Shortcut and re-add it from the link above.

## Building them by hand

If you'd rather build the Shortcuts yourself (e.g. to customize them, or if the links above ever go stale), here are the exact steps, with placeholders to replace with your own values.

Placeholders used below:
- `<HOST>` → server hostname, e.g. `clip.anto.sh` or `yuno.tailxxxx.ts.net`
- `<PORT>` → port, e.g. `443` (domain+traefik) or a custom port, e.g. `23456` (tailscale)
- `<TOKEN>` → the shared token (CLIPSYNC_TOKEN)
- `<SCHEME>` → `https` if the port is `443`, otherwise `http`

Full URL to use in the Shortcuts: `<SCHEME>://<HOST>[:<PORT>]/clip` (omit `:<PORT>` if it's 443).

### "Send clipboard" Shortcut (push)

1. Action **"Get Clipboard"**
2. Action **"Get Contents of URL"**:
   - URL: `<SCHEME>://<HOST>[:<PORT>]/clip`
   - Method: `POST`
   - Header: `Authorization: Bearer <TOKEN>`
   - Body (JSON): `{"text": [clipboard], "source": "iphone"}`

### "Receive clipboard" Shortcut (pull)

1. Action **"Get Contents of URL"**:
   - URL: `<SCHEME>://<HOST>[:<PORT>]/clip`
   - Method: `GET`
   - Header: `Authorization: Bearer <TOKEN>`
2. Action **"Get Dictionary Value"** → key `text`
3. Action **"Copy to Clipboard"**

## Tips

- Make sure your phone is connected to Tailscale (Tailscale app active) before running the shortcut, if the server is reached via its Tailscale hostname.
- Add both shortcuts to the **Action Button** (one with a single press, the other via Siri/widget) or to the Home Screen for quick access.
- You can also add them to the Share Sheet ("Show in Share Sheet") to send selected text directly without going through the clipboard.
- To check the server is reachable before using the shortcuts: "Get Contents of URL" action on `<SCHEME>://<HOST>[:<PORT>]/health`, should respond `{"ok": true}`.

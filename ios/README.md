# ClipSync — mobile client (iOS Shortcuts example)

Any device that can make an HTTP request with a custom header can act as a client — this page walks through one concrete example, iOS Shortcuts. The same two calls (`POST`/`GET` on `/clip` with a `Bearer` token) map directly onto Tasker or Automate on Android, or any other phone automation app.

There are no files to install for the iOS version: the Shortcuts are built by hand in the **Shortcuts** app, once. Below are the exact steps, with placeholders to replace with your own values (also printed at the end of the server installation, or ask whoever installed the server).

Placeholders used below:
- `<HOST>` → server hostname, e.g. `clip.anto.sh` or `yuno.tailxxxx.ts.net`
- `<PORT>` → port, e.g. `443` (domain+traefik) or a custom port, e.g. `23456` (tailscale)
- `<TOKEN>` → the shared token (CLIPSYNC_TOKEN)
- `<SCHEME>` → `https` if the port is `443`, otherwise `http`

Full URL to use in the Shortcuts: `<SCHEME>://<HOST>[:<PORT>]/clip` (omit `:<PORT>` if it's 443).

## "Send clipboard" Shortcut (push)

1. Action **"Get Clipboard"**
2. Action **"Get Contents of URL"**:
   - URL: `<SCHEME>://<HOST>[:<PORT>]/clip`
   - Method: `POST`
   - Header: `Authorization: Bearer <TOKEN>`
   - Body (JSON): `{"text": [clipboard], "source": "iphone"}`

## "Receive clipboard" Shortcut (pull)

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

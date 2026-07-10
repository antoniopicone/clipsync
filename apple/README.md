# ClipSync — Apple client (Shortcuts: iPhone, iPad, Mac)

Any device that can make an HTTP request with a custom header can act as a client — this page walks through one concrete example, Apple's Shortcuts app. The same two calls (`POST`/`GET` on `/clip` with a `Bearer` token) map directly onto Tasker or Automate on Android, or any other automation app.

Shortcuts.app is universal across **iOS, iPadOS, and macOS** (Monterey/12 or later) — the same two Shortcuts below run unmodified on all three. Add them once per device (each device asks for the server URL/token on first run), or sign in to the same Apple ID and let iCloud sync your personal copy across your iPhone, iPad, and Mac automatically.

## Ready-made Shortcuts (recommended)

Tap to add these directly to the Shortcuts app on iPhone, iPad, or Mac — no manual setup needed:

- **[Copy to clipsync](https://www.icloud.com/shortcuts/a1c3ab1a949344ba987b14dfcfd0825a)** (push)
- **[Paste from clipsync](https://www.icloud.com/shortcuts/ae71c2f0135b424f9416120606a69156)** (pull)

The first time you add each one, it will ask two questions:
- **ClipSync server URL** — the base URL, e.g. `https://clip.anto.sh` or `http://<tailscale-host>:<port>` (also printed at the end of the server installation, or ask whoever installed the server)
- **ClipSync token** — the shared token (`CLIPSYNC_TOKEN`), without the `Bearer ` prefix

Your answers are baked into your personal copy of the Shortcut — you won't be asked again on subsequent runs. If you ever need to change host or token, delete the Shortcut and re-add it from the link above. Each device (iPhone, iPad, Mac) keeps its own copy, even if synced via iCloud, so you only need to answer once per device unless you delete and re-add.

## Building them by hand

If you'd rather build the Shortcuts yourself (e.g. to customize them, or if the links above ever go stale), here are the exact steps, with placeholders to replace with your own values. Identical on iPhone, iPad, and Mac — the Shortcuts editor and available actions are the same on all three.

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

> Tip: the `source` field is just a label shown to whoever inspects the clip — if you run the same Shortcut on several devices, replace the hardcoded `"iphone"` with a **"Get Device Details" → Device Name** action so pushes are correctly labeled `"Antonio's iPad"` etc. on whichever device sent them, without needing a separate Shortcut per device.

## Quick access, per device

The Tailscale connectivity note applies everywhere: make sure the device is connected to your tailnet (Tailscale app active) before running the shortcut, if the server is reached via its Tailscale hostname. Then, for quick access:

**iPhone**
- Assign to the **Action Button** (iPhone 15 Pro or later) — single press for one shortcut, long-press/Siri for the other.
- Add to the **Home Screen** or **Control Center** (Shortcuts tile) for a one-tap launch.
- Enable **"Show in Share Sheet"** to send selected text directly, without going through the system clipboard first.
- Bind them to **Back Tap** (Settings → Accessibility → Touch → Back Tap): set **Double Tap** → "Copy to clipsync" (push) and **Triple Tap** → "Paste from clipsync" (pull), so both actions are reachable with no Home Screen/app switching at all.

**iPad**
- Add to the **Home Screen** or a **Home/Lock Screen widget** (Shortcuts widget, pick the specific shortcut) for one-tap access.
- Enable **"Show in Share Sheet"**, same as iPhone.
- With a hardware keyboard attached, assign a real keyboard shortcut: open the Shortcut, tap the **(i)** details button, **"Add Keyboard Shortcut"** — works the same way as on Mac (iPadOS 15+).

**Mac**
- Open the Shortcut, click the **(i)** details button, **"Add Keyboard Shortcut"** to bind it directly — no need for Automator.
- Enable **"Pin in Menu Bar"** (Shortcuts app settings) for a menu bar launcher, or trigger it from Spotlight/Dock.
- Can also be run from Terminal: `shortcuts run "Copy to clipsync"` — useful if you want to wrap it in your own script or bind it via a third-party launcher (Raycast, Alfred, BetterTouchTool, skhd, …).

To check the server is reachable before using the shortcuts on any device: "Get Contents of URL" action on `<SCHEME>://<HOST>[:<PORT>]/health`, should respond `{"ok": true}`.

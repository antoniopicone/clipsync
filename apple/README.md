# ClipSync — Apple client (Shortcuts: iPhone, iPad, Mac)

Any device that can make an HTTP request with a custom header can act as a client — this page walks through one concrete example, Apple's Shortcuts app. The same calls (`POST`/`GET` on `/clip` for text, `/clip/file` for images and files, both with a `Bearer` token) map directly onto Tasker or Automate on Android, or any other automation app.

Shortcuts.app is universal across **iOS, iPadOS, and macOS** (Monterey/12 or later) — the same Shortcuts below run unmodified on all three. Add them once per device (each device asks for the server URL/token on first run), or sign in to the same Apple ID and let iCloud sync your personal copy across your iPhone, iPad, and Mac automatically.

## Ready-made Shortcuts (recommended)

Tap to add these directly to the Shortcuts app on iPhone, iPad, or Mac — no manual setup needed:

- **[Copy to clipsync](https://www.icloud.com/shortcuts/a1c3ab1a949344ba987b14dfcfd0825a)** (push text)
- **[Paste from clipsync](https://www.icloud.com/shortcuts/ae71c2f0135b424f9416120606a69156)** (pull text)

These two cover **text only**. For images and files, build the "file" pair yourself — see [Images and files](#images-and-files) below; it's a few extra actions on top of the same pattern.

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

1. Action **"If"** → `Shortcut Input` **has any value**:
   - Set variable `Content` = `Shortcut Input`
   - **Otherwise**: Action **"Get Clipboard"** → set variable `Content` = its result
2. Action **"Get Contents of URL"**:
   - URL: `<SCHEME>://<HOST>[:<PORT>]/clip`
   - Method: `POST`
   - Header: `Authorization: Bearer <TOKEN>`
   - Body (JSON): `{"text": [Content], "source": "iphone"}`

The `If`/`Otherwise` on `Shortcut Input` is what makes the same Shortcut work two ways: run it directly (Action Button, Back Tap, widget) and it falls back to whatever's on the clipboard; **run it from the Share Sheet** and it uses whatever text/link you shared instead — see [Share Sheet](#share-sheet) below to wire that up.

### "Receive clipboard" Shortcut (pull)

1. Action **"Get Contents of URL"**:
   - URL: `<SCHEME>://<HOST>[:<PORT>]/clip`
   - Method: `GET`
   - Header: `Authorization: Bearer <TOKEN>`
2. Action **"Get Dictionary Value"** → key `kind`
3. Action **"If"** → `kind` is `text`:
   - Action **"Get Dictionary Value"** (on the same URL result) → key `text`
   - Action **"Copy to Clipboard"**
   - **Otherwise**: Action **"Show Alert"** — "Last shared item is a file/image — use 'Paste file from clipsync' instead" (see [Images and files](#images-and-files))

(Step 3's `If`/`Otherwise` is optional — if you never expect a file to be pushed to this ClipSync instance, steps 1-2 + a plain "Get Dictionary Value" → `text` → "Copy to Clipboard" still work exactly as before.)

> Tip: the `source` field is just a label shown to whoever inspects the clip — if you run the same Shortcut on several devices, replace the hardcoded `"iphone"` with a **"Get Device Details" → Device Name** action so pushes are correctly labeled `"Antonio's iPad"` etc. on whichever device sent them, without needing a separate Shortcut per device.

## Images and files

Same server, two more endpoints: `POST`/`GET` on `/clip/file` (multipart, instead of JSON) for the actual bytes. Build these as a **separate** pair of Shortcuts rather than trying to branch push-side on content type — Shortcuts' "Get Clipboard" already returns whatever is on the pasteboard (text, image, or file) with the right type attached, so there's nothing to detect, just a different action to send it with.

### "Copy file to clipsync" Shortcut (push)

1. Action **"If"** → `Shortcut Input` **has any value**:
   - Set variable `Content` = `Shortcut Input`
   - **Otherwise**: Action **"Get Clipboard"** → set variable `Content` = its result
2. Action **"Get Contents of URL"**:
   - URL: `<SCHEME>://<HOST>[:<PORT>]/clip/file`
   - Method: `POST`
   - Header: `Authorization: Bearer <TOKEN>`
   - Request Body: **Form**
     - Field `file` (type **File**) = `[Content]`
     - Field `source` (type **Text**) = `"iphone"` (or a **Device Details → Device Name** action, same tip as above)

Works whether the clipboard/input holds an image (screenshot, copied photo) or a file (e.g. copied from the Files app) — Shortcuts encodes either one as the `file` form field automatically. Same manual-or-Share-Sheet duality as the text Shortcut above.

### "Paste file from clipsync" Shortcut (pull)

1. Action **"Get Contents of URL"**:
   - URL: `<SCHEME>://<HOST>[:<PORT>]/clip`
   - Method: `GET`
   - Header: `Authorization: Bearer <TOKEN>`
2. Action **"Get Dictionary Value"** → key `kind`
3. Action **"If"** → `kind` is `file`:
   - Action **"Get Contents of URL"**:
     - URL: `<SCHEME>://<HOST>[:<PORT>]/clip/file`
     - Method: `GET`
     - Header: `Authorization: Bearer <TOKEN>`
   - Action **"Copy to Clipboard"** (pastes the file/image directly into apps that accept it — Messages, Photos, Files "Paste", etc.) — optionally add **"Save File"** before it to also keep a copy in Files/On My iPhone
   - **Otherwise**: Action **"Show Alert"** — "Last shared item is text — use 'Paste from clipsync' instead"

> The 25MB default upload cap (`CLIPSYNC_MAX_FILE_MB` on the server) applies here too — a `413` response from the push Shortcut means the file was too big.

## Share Sheet

Both push Shortcuts already branch on `Shortcut Input` (see above), so enabling the Share Sheet is just a settings change — no extra actions:

1. Open the Shortcut, tap the **(i)** details button → **"Show in Share Sheet"**.
2. Under **"Share Sheet Types"**, restrict to what that Shortcut actually handles:
   - "Send clipboard" (text push) → **Text**, and optionally **URLs**/**Safari web pages** if you want to share links from Safari/other apps too.
   - "Copy file to clipsync" (file push) → **Images**, **Files**, and optionally **Media**/**Videos** if you plan to share those too.

Once enabled, the Shortcut shows up in the system Share Sheet (the row of app icons under **Share** in Photos, Safari, Files, Messages, etc.) — sharing a photo straight from Photos, for instance, runs the file Shortcut with that photo as `Shortcut Input`, skipping the copy-to-clipboard step entirely.

> Sharing **multiple items at once** works too — Shortcuts runs the upload action once per item automatically — but since the server only keeps the *last* push, only the final item you shared ends up on the shared clipboard. Share one item at a time if you want a predictable result.

## Quick access, per device

The Tailscale connectivity note applies everywhere: make sure the device is connected to your tailnet (Tailscale app active) before running the shortcut, if the server is reached via its Tailscale hostname. Then, for quick access:

**iPhone**
- Assign to the **Action Button** (iPhone 15 Pro or later) — single press for one shortcut, long-press/Siri for the other.
- Add to the **Home Screen** or **Control Center** (Shortcuts tile) for a one-tap launch.
- Enable the **[Share Sheet](#share-sheet)** to send selected text, photos, or files directly, without going through the system clipboard first.
- Bind them to **Back Tap** (Settings → Accessibility → Touch → Back Tap): set **Double Tap** → "Copy to clipsync" (push) and **Triple Tap** → "Paste from clipsync" (pull), so both actions are reachable with no Home Screen/app switching at all.

**iPad**
- Add to the **Home Screen** or a **Home/Lock Screen widget** (Shortcuts widget, pick the specific shortcut) for one-tap access.
- Enable the **[Share Sheet](#share-sheet)**, same as iPhone.
- With a hardware keyboard attached, assign a real keyboard shortcut: open the Shortcut, tap the **(i)** details button, **"Add Keyboard Shortcut"** — works the same way as on Mac (iPadOS 15+).

**Mac**
- Open the Shortcut, click the **(i)** details button, **"Add Keyboard Shortcut"** to bind it directly — no need for Automator.
- Enable **"Pin in Menu Bar"** (Shortcuts app settings) for a menu bar launcher, or trigger it from Spotlight/Dock.
- Can also be run from Terminal: `shortcuts run "Copy to clipsync"` — useful if you want to wrap it in your own script or bind it via a third-party launcher (Raycast, Alfred, BetterTouchTool, skhd, …).

To check the server is reachable before using the shortcuts on any device: "Get Contents of URL" action on `<SCHEME>://<HOST>[:<PORT>]/health`, should respond `{"ok": true}`.

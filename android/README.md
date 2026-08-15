# ClipSync — Android client (Tasker)

Any device that can make an HTTP request with a custom header can act as a client — Tasker is the concrete example on this page, since it's the most capable general-purpose automation app on Android for this kind of thing. The same calls (`POST`/`GET` on `/clip` for text, `/clip/file` for images and files, both with a `Bearer` token) map onto Automate, MacroDroid, or any other Android automation app that can make HTTP requests and read the clipboard or a file — see [Alternatives to Tasker](#alternatives-to-tasker).

Placeholders used below:
- `<HOST>` → server hostname, e.g. `clip.anto.sh` or `yuno.tailxxxx.ts.net`
- `<PORT>` → port, e.g. `443` (domain+traefik) or a custom port, e.g. `23456` (tailscale)
- `<TOKEN>` → the shared token (`CLIPSYNC_TOKEN`)
- `<SCHEME>` → `https` if the port is `443`, otherwise `http`

## Prerequisites

- **Tasker** (Play Store, paid with a free trial).
- Android 10+ restricts background clipboard reads: grant Tasker the **Accessibility Service** permission (Tasker prompts for this on first clipboard use, or enable it manually in **Settings → Accessibility → Tasker**) so "Clipboard Get" works even when Tasker isn't the foreground app.
- Disable battery optimization for Tasker (**Settings → Apps → Tasker → Battery → Unrestricted**) so triggered Tasks aren't killed in the background.

## Push text ("ClipSync: Push" Task)

1. **Variable Set** `%source` = a label for this device, e.g. `android-phone` (hardcode it once, same idea as the Apple Shortcuts' `"iphone"` default).
2. **Clipboard Get** (category *Variables*) → fills `%CLIP` with the current clipboard text.
3. **JavaScriptlet** (category *Code*) — builds a properly JSON-escaped body so you don't have to hand-escape quotes/newlines that might be in `%CLIP`:
   ```js
   setLocal("body", JSON.stringify({text: local("CLIP"), source: local("source")}));
   ```
4. **HTTP Request** (category *Net*):
   - Method: `POST`
   - URL: `<SCHEME>://<HOST>:<PORT>/clip`
   - Headers: `Authorization: Bearer <TOKEN>` / `Content-Type: application/json`
   - Body: `%body`
5. **Flash** (or **Notify**) — `Copied "%CLIP" to the shared clipboard`, for confirmation.

## Pull text ("ClipSync: Pull" Task)

1. **HTTP Request**:
   - Method: `GET`
   - URL: `<SCHEME>://<HOST>:<PORT>/clip`
   - Header: `Authorization: Bearer <TOKEN>`
   - Response body ends up in `%http_data`.
2. **JavaScriptlet** — parse the JSON and branch on `kind`:
   ```js
   var r = JSON.parse(local("http_data"));
   setLocal("kind", r.kind);
   setLocal("text", r.text || "");
   setLocal("filename", r.filename || "");
   ```
3. **If** `%kind` `Eq` `text`:
   - **Clipboard Set** `%text`
   - **Flash** `Pulled "%text" from the shared clipboard`
4. **Else**:
   - **Flash** `Last shared item is a file/image ("%filename") — run "ClipSync: Pull file" instead`

> Tip: newer Tasker versions can auto-parse JSON via the HTTP Request action's own **"Structure Output"** toggle instead of the JavaScriptlet in step 2 — use whichever you find more reliable on your Tasker version; the JavaScriptlet approach above works identically across versions.

## Images and files

Same server, same `/clip/file` multipart endpoint as the other clients. Tasker's **HTTP Request** action supports a **Form** body with a file part, so no extra plugin is needed.

### "ClipSync: Push file" Task

Two ways to feed it a file:
- **Manually**: start with a **"File Picker"** action to choose an image or document, storing the result in `%file_path`.
- **From the Share Sheet**: a **Profile** with event **"Intent Received"** (Action `android.intent.action.SEND`, Mime Type `image/*` or `*/*`) delivers the shared content as a `content://` URI in `%astream` — most Tasker versions' HTTP Request action accepts that directly as the file value; if yours doesn't, add a **"File Copy"** action first to land it at a real path.

Then, in the Task itself:
1. **HTTP Request**:
   - Method: `POST`
   - URL: `<SCHEME>://<HOST>:<PORT>/clip/file`
   - Header: `Authorization: Bearer <TOKEN>`
   - Body Type: **Form**
     - Field `file`, type **File**, value `%file_path` (or `%astream`)
     - Field `source`, type **Text**, value `%source`
2. **Flash** — `Copied "%file_path" to the shared clipboard`

### "ClipSync: Pull file" Task

1. **HTTP Request** `GET` on `/clip` (as in text pull above) → parse `%kind` / `%filename` / `%content_type` the same way, adding `content_type` to the JavaScriptlet's parsed fields.
2. **If** `%kind` `Eq` `file`:
   - **Create Directory** `/storage/emulated/0/Download/ClipSync` (if it doesn't already exist)
   - **HTTP Request**:
     - Method: `GET`
     - URL: `<SCHEME>://<HOST>:<PORT>/clip/file`
     - Header: `Authorization: Bearer <TOKEN>`
     - Output File: `/storage/emulated/0/Download/ClipSync/%filename`
   - **If** `%content_type` `Matches` `image/*`: **Notify**, attaching the downloaded image so it previews directly in the notification (long-press → Share/Copy from there).
   - **Else**: **Notify** with a tap action that opens the file (**Intent**, Action `android.intent.action.VIEW`, on the saved path) — Android has no system-wide "paste a file" concept outside specific apps, so opening/sharing it from there is the practical equivalent of pasting.
3. **Else**: **Flash** `Last shared item is text — run "ClipSync: Pull" instead`.

> Same 25MB default cap (`CLIPSYNC_MAX_FILE_MB` on the server) as the other clients — a `413` HTTP status means the file was too big.

## Quick access

- **Quick Settings tile**: Tasker can expose any Task as a Quick Settings tile (long-press the Task → **"Add to Quick Settings"**) — pull down the notification shade, tap the tile, done.
- **Home screen widget**: add a **Task** Tasker widget for one-tap launch without opening the app.
- **Share Sheet**: the "Intent Received" Profile from the file push Task above makes both files and (with an additional `text/plain` Mime Type Profile) plain text shareable from any app's system Share menu — the Android equivalent of the iOS Share Sheet integration.
- Any Task can also be bound to an **NFC tag** or a **fingerprint gesture** (device-dependent) for a physical one-touch trigger, similar in spirit to the iPhone's Back Tap.

## Alternatives to Tasker

- **[Automate](https://llamalab.com/automate/)** (free): has an equivalent HTTP block plus clipboard/file/Share-Sheet blocks; the request shapes above translate directly to its flowchart-style blocks.
- **[MacroDroid](https://www.macrodroid.com/)** (free/paid): also has an HTTP Request action and clipboard/Share triggers.

To check the server is reachable before using any Task: **HTTP Request** `GET` on `<SCHEME>://<HOST>:<PORT>/health`, should respond `{"ok": true}`.

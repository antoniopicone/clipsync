import os
import time
from fastapi import FastAPI, File, Form, Header, HTTPException, UploadFile
from fastapi.responses import Response
from pydantic import BaseModel

# Shared secret token — set via env var, checked on every request.
# Even though this sits behind Tailscale, it's a cheap extra layer.
AUTH_TOKEN = os.environ.get("CLIPSYNC_TOKEN", "change-me")

# Upper bound on file/image pushes, to keep the in-memory store bounded.
MAX_FILE_BYTES = int(os.environ.get("CLIPSYNC_MAX_FILE_MB", "25")) * 1024 * 1024

app = FastAPI(title="ClipSync")

# In-memory store: last clipboard content (text or file) + timestamp + source device.
# Simple by design — no history, no DB. Restart = clean slate.
_state = {
    "kind": "text",  # "text" or "file"
    "text": "",
    "filename": None,
    "content_type": None,
    "size": 0,
    "data": b"",
    "updated_at": 0,
    "source": None,
}


class ClipPayload(BaseModel):
    text: str
    source: str | None = None  # free-form client label, e.g. device hostname or platform name


def check_auth(authorization: str | None):
    if authorization != f"Bearer {AUTH_TOKEN}":
        raise HTTPException(status_code=401, detail="Unauthorized")


@app.post("/clip")
def push_clip(payload: ClipPayload, authorization: str | None = Header(default=None)):
    check_auth(authorization)
    _state["kind"] = "text"
    _state["text"] = payload.text
    _state["filename"] = None
    _state["content_type"] = None
    _state["size"] = 0
    _state["data"] = b""
    _state["updated_at"] = time.time()
    _state["source"] = payload.source
    return {"ok": True, "updated_at": _state["updated_at"]}


@app.post("/clip/file")
async def push_clip_file(
    file: UploadFile = File(...),
    source: str | None = Form(default=None),
    authorization: str | None = Header(default=None),
):
    check_auth(authorization)
    data = await file.read()
    if len(data) > MAX_FILE_BYTES:
        raise HTTPException(
            status_code=413,
            detail=f"File exceeds the {MAX_FILE_BYTES // (1024 * 1024)}MB limit",
        )
    _state["kind"] = "file"
    _state["text"] = ""
    _state["filename"] = file.filename or "clipboard-file"
    _state["content_type"] = file.content_type or "application/octet-stream"
    _state["size"] = len(data)
    _state["data"] = data
    _state["updated_at"] = time.time()
    _state["source"] = source
    return {"ok": True, "updated_at": _state["updated_at"]}


@app.get("/clip")
def get_clip(authorization: str | None = Header(default=None)):
    check_auth(authorization)
    return {
        "kind": _state["kind"],
        "text": _state["text"],
        "filename": _state["filename"],
        "content_type": _state["content_type"],
        "size": _state["size"],
        "updated_at": _state["updated_at"],
        "source": _state["source"],
    }


@app.get("/clip/file")
def get_clip_file(authorization: str | None = Header(default=None)):
    check_auth(authorization)
    if _state["kind"] != "file" or not _state["data"]:
        raise HTTPException(status_code=404, detail="No file currently on the shared clipboard")
    filename = _state["filename"] or "clipboard-file"
    return Response(
        content=_state["data"],
        media_type=_state["content_type"] or "application/octet-stream",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )


@app.get("/health")
def health():
    return {"ok": True}

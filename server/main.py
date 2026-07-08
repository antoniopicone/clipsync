import os
import time
from fastapi import FastAPI, Header, HTTPException
from pydantic import BaseModel

# Shared secret token — set via env var, checked on every request.
# Even though this sits behind Tailscale, it's a cheap extra layer.
AUTH_TOKEN = os.environ.get("CLIPSYNC_TOKEN", "change-me")

app = FastAPI(title="ClipSync")

# In-memory store: last clipboard content + timestamp + source device.
# Simple by design — no history, no DB. Restart = clean slate.
_state = {"text": "", "updated_at": 0, "source": None}


class ClipPayload(BaseModel):
    text: str
    source: str | None = None  # free-form client label, e.g. device hostname or platform name


def check_auth(authorization: str | None):
    if authorization != f"Bearer {AUTH_TOKEN}":
        raise HTTPException(status_code=401, detail="Unauthorized")


@app.post("/clip")
def push_clip(payload: ClipPayload, authorization: str | None = Header(default=None)):
    check_auth(authorization)
    _state["text"] = payload.text
    _state["updated_at"] = time.time()
    _state["source"] = payload.source
    return {"ok": True, "updated_at": _state["updated_at"]}


@app.get("/clip")
def get_clip(authorization: str | None = Header(default=None)):
    check_auth(authorization)
    return _state


@app.get("/health")
def health():
    return {"ok": True}

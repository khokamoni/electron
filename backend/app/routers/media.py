import base64
import hashlib
import os
import uuid
from datetime import datetime, timedelta, timezone
from typing import Literal
import jwt
from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.responses import FileResponse
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from ..config import settings
from ..database import get_db
from ..models import AudioRecording, User
from ..security import get_current_user, require_admin
from ..ws_manager import ws_manager

router = APIRouter(prefix="/api/v1/media", tags=["LiveKit WebRTC Media & Recordings"])

RECORDINGS_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(__file__))), "recordings")
os.makedirs(RECORDINGS_DIR, exist_ok=True)


class LiveKitTokenRequest(BaseModel):
    room_name: str = Field(min_length=1, max_length=128)
    can_publish: bool = True
    can_subscribe: bool = True


class RecordingUploadRequest(BaseModel):
    device_id: str = Field(min_length=1, max_length=64)
    duration_seconds: int = Field(ge=0, default=0)
    media_type: Literal["audio", "video"] = "audio"
    camera_lens: str | None = None
    audio_base64: str | None = None
    media_base64: str | None = None
    sha256_hash: str | None = None


@router.post("/recordings", status_code=status.HTTP_201_CREATED)
async def upload_node_recording(
    req: RecordingUploadRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    raw_b64 = req.media_base64 or req.audio_base64
    if not raw_b64:
        raise HTTPException(status_code=400, detail="Missing media payload")
    try:
        raw_bytes = base64.b64decode(raw_b64)
    except Exception as exc:
        raise HTTPException(status_code=400, detail="Invalid base64 media payload") from exc

    computed_hash = hashlib.sha256(raw_bytes).hexdigest()[:32].upper()
    rec_id = f"rec_{uuid.uuid4().hex[:12]}"
    ext = "mp4" if req.media_type == "video" else "m4a"
    file_path = os.path.join(RECORDINGS_DIR, f"{rec_id}.{ext}")
    with open(file_path, "wb") as f:
        f.write(raw_bytes)

    rec = AudioRecording(
        id=rec_id,
        device_id=req.device_id,
        user_id=current_user.id,
        media_type=req.media_type,
        camera_lens=req.camera_lens,
        duration_seconds=req.duration_seconds,
        sha256_hash=req.sha256_hash or computed_hash,
        file_path=file_path,
        size_bytes=len(raw_bytes),
    )
    db.add(rec)
    await db.commit()

    await ws_manager.broadcast(
        "fleet:telemetry",
        {
            "event": "RECORDING_UPLOADED",
            "recording_id": rec_id,
            "device_id": req.device_id,
            "media_type": req.media_type,
            "camera_lens": req.camera_lens,
            "duration_seconds": req.duration_seconds,
            "sha256_hash": rec.sha256_hash,
        },
    )
    return {
        "id": rec.id,
        "device_id": rec.device_id,
        "media_type": rec.media_type,
        "camera_lens": rec.camera_lens,
        "duration_seconds": rec.duration_seconds,
        "sha256_hash": rec.sha256_hash,
        "size_bytes": rec.size_bytes,
    }


@router.get("/recordings")
async def list_node_recordings(
    _: User = Depends(require_admin),
    db: AsyncSession = Depends(get_db),
):
    res = await db.execute(select(AudioRecording).order_by(AudioRecording.created_at.desc()))
    return [
        {
            "id": r.id,
            "device_id": r.device_id,
            "user_id": r.user_id,
            "media_type": r.media_type,
            "camera_lens": r.camera_lens,
            "duration_seconds": r.duration_seconds,
            "sha256_hash": r.sha256_hash,
            "size_bytes": r.size_bytes,
            "created_at": r.created_at.isoformat(),
        }
        for r in res.scalars().all()
    ]


@router.get("/recordings/{recording_id}")
async def download_node_recording(
    recording_id: str,
    _: User = Depends(require_admin),
    db: AsyncSession = Depends(get_db),
):
    res = await db.execute(select(AudioRecording).where(AudioRecording.id == recording_id))
    rec = res.scalar_one_or_none()
    if rec is None or not os.path.exists(rec.file_path):
        raise HTTPException(status_code=404, detail="Recording not found")
    is_video = rec.media_type == "video"
    return FileResponse(
        rec.file_path,
        media_type="video/mp4" if is_video else "audio/mp4",
        filename=f"{rec.id}.{'mp4' if is_video else 'm4a'}",
    )


@router.post("/token")
async def create_livekit_token(
    req: LiveKitTokenRequest,
    current_user: User = Depends(get_current_user),
):
    # RBAC: Only Admins can subscribe to node surveillance streams (node_stream_*)
    if req.room_name.startswith("node_stream_") and req.can_subscribe and current_user.account_type != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only Admin users can subscribe to node surveillance streams.",
        )

    now = datetime.now(timezone.utc)
    exp = now + timedelta(hours=4)
    payload = {
        "iss": settings.livekit_api_key,
        "sub": current_user.id,
        "name": current_user.name,
        "nbf": int(now.timestamp()),
        "exp": int(exp.timestamp()),
        "video": {
            "roomJoin": True,
            "room": req.room_name,
            "canPublish": req.can_publish,
            "canSubscribe": req.can_subscribe,
            "canPublishData": True,
        },
    }
    token = jwt.encode(payload, settings.livekit_api_secret, algorithm="HS256")
    return {
        "token": token,
        "url": settings.livekit_url,
        "room_name": req.room_name,
    }

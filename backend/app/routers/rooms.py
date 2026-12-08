import json
import uuid
from datetime import datetime, timezone
from fastapi import APIRouter, Depends, WebSocket, WebSocketDisconnect
from pydantic import BaseModel
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from ..database import get_db
from ..models import ChatMessage, ChatRoom, User
from ..schemas import ChatMessageCreate, ChatMessageResponse
from ..security import decode_token, get_current_user
from ..ws_manager import ws_manager

router = APIRouter(tags=["Encrypted Comms"])


def _to_message_response(m: ChatMessage) -> ChatMessageResponse:
    amplitudes = json.loads(m.waveform_json) if m.waveform_json else None
    return ChatMessageResponse(
        id=m.id,
        room_id=m.room_id,
        sender_id=m.sender_id,
        sender_name=m.sender_name,
        type=m.msg_type,
        content=m.content,
        is_encrypted=m.is_encrypted,
        timestamp=m.timestamp,
        status=m.status,
        voice_duration_seconds=m.voice_duration_seconds,
        waveform_amplitudes=amplitudes,
        media_path=m.media_path,
        tamper_sha256=m.tamper_sha256,
        watermark_meta=m.watermark_meta,
        latitude=m.latitude,
        longitude=m.longitude,
        location_label=m.location_label,
        ttl_seconds=m.ttl_seconds,
        expires_at=m.expires_at,
    )


def _extract_member_ids(description: str) -> list[str]:
    marker = "[members:"
    idx = description.rfind(marker)
    if idx == -1:
        return []
    end = description.find("]", idx)
    if end == -1:
        return []
    raw = description[idx + len(marker):end]
    return [p.strip() for p in raw.split(",") if p.strip()]


def _strip_member_tag(description: str) -> str:
    marker = "[members:"
    idx = description.rfind(marker)
    if idx == -1:
        return description
    return description[:idx].strip()


class ChatRoomCreate(BaseModel):
    id: str
    name: str
    room_type: str = "group"
    description: str = ""
    disappearing_ttl: int = 300
    participant_ids: list[str] = []


class CallSignalRequest(BaseModel):
    call_id: str
    event: str  # INCOMING_CALL | CALL_ACCEPTED | CALL_DECLINED | CALL_ENDED
    room_name: str
    call_type: str = "voice"  # voice | video
    title: str = "Encrypted Call"
    is_group: bool = False
    target_user_ids: list[str] = []


@router.get("/api/v1/rooms")
async def list_rooms(current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(ChatRoom).order_by(ChatRoom.updated_at.desc()))
    rooms = result.scalars().all()
    visible = []
    for r in rooms:
        members = _extract_member_ids(r.description or "")
        is_allowed = (
            r.id == "room_hq_command"
            or current_user.id in members
            or (r.room_type == "direct" and current_user.id in r.id)
            or (not members and r.room_type == "group")
        )
        if not is_allowed:
            continue
        visible.append(
            {
                "id": r.id,
                "name": r.name,
                "room_type": r.room_type,
                "description": _strip_member_tag(r.description or ""),
                "disappearing_ttl": r.disappearing_ttl,
                "participant_ids": members,
                "updated_at": r.updated_at.isoformat(),
            }
        )
    return visible


@router.post("/api/v1/rooms", status_code=201)
async def create_or_update_room(
    req: ChatRoomCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    now = datetime.now(timezone.utc)
    members = sorted(set([current_user.id, *req.participant_ids]))
    tagged_desc = f"{req.description.strip()} [members:{','.join(members)}]".strip()

    room_res = await db.execute(select(ChatRoom).where(ChatRoom.id == req.id))
    room = room_res.scalar_one_or_none()
    if room is None:
        room = ChatRoom(
            id=req.id,
            name=req.name,
            room_type=req.room_type,
            description=tagged_desc,
            disappearing_ttl=req.disappearing_ttl,
            updated_at=now,
        )
        db.add(room)
    else:
        room.name = req.name
        room.room_type = req.room_type
        room.description = tagged_desc
        room.disappearing_ttl = req.disappearing_ttl
        room.updated_at = now
    await db.commit()

    payload = {
        "id": room.id,
        "name": room.name,
        "room_type": room.room_type,
        "description": req.description.strip(),
        "disappearing_ttl": room.disappearing_ttl,
        "participant_ids": members,
        "updated_at": now.isoformat(),
    }
    await ws_manager.broadcast(
        "fleet:broadcast",
        {
            "event": "ROOM_CREATED",
            "room": payload,
            "created_by": current_user.id,
        },
    )
    return payload


_pending_calls: dict[str, dict] = {}


@router.post("/api/v1/calls/signal")
async def send_call_signal(
    req: CallSignalRequest,
    current_user: User = Depends(get_current_user),
):
    payload = {
        "event": req.event,
        "call_id": req.call_id,
        "room_name": req.room_name,
        "call_type": req.call_type,
        "title": req.title,
        "is_group": req.is_group,
        "caller_id": current_user.id,
        "caller_name": current_user.name,
        "caller_entity": current_user.entity,
        "target_user_ids": req.target_user_ids,
        "timestamp": datetime.now(timezone.utc).isoformat(),
    }
    if req.event == "INCOMING_CALL":
        _pending_calls[req.call_id] = payload
    elif req.event in ("CALL_ACCEPTED", "CALL_DECLINED", "CALL_ENDED"):
        _pending_calls.pop(req.call_id, None)

    await ws_manager.broadcast("fleet:broadcast", payload)
    return {"status": "sent", "event": req.event, "call_id": req.call_id}


@router.get("/api/v1/calls/pending")
async def get_pending_calls(current_user: User = Depends(get_current_user)):
    results = []
    for call in list(_pending_calls.values()):
        if call.get("caller_id") == current_user.id:
            continue
        targets = call.get("target_user_ids") or []
        if not targets or current_user.id in targets:
            results.append(call)
    return results


@router.get("/api/v1/rooms/{room_id}/messages", response_model=list[ChatMessageResponse])
async def get_room_messages(
    room_id: str,
    _: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    now = datetime.now(timezone.utc)
    result = await db.execute(
        select(ChatMessage)
        .where(ChatMessage.room_id == room_id)
        .order_by(ChatMessage.timestamp.asc())
    )
    messages = [
        m for m in result.scalars().all() if m.expires_at is None or m.expires_at > now
    ]
    return [_to_message_response(m) for m in messages]


@router.post("/api/v1/rooms/{room_id}/messages", response_model=ChatMessageResponse, status_code=201)
async def send_room_message(
    room_id: str,
    req: ChatMessageCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    msg_id = req.id or f"msg_{uuid.uuid4().hex[:16]}"
    now = datetime.now(timezone.utc)

    # Ensure room exists
    room_res = await db.execute(select(ChatRoom).where(ChatRoom.id == room_id))
    room = room_res.scalar_one_or_none()
    if room is None:
        room = ChatRoom(id=room_id, name=room_id, updated_at=now)
        db.add(room)
    else:
        room.updated_at = now

    msg = ChatMessage(
        id=msg_id,
        room_id=room_id,
        sender_id=current_user.id,
        sender_name=current_user.name,
        msg_type=req.type,
        content=req.content,
        is_encrypted=req.is_encrypted,
        timestamp=now,
        status="delivered",
        voice_duration_seconds=req.voice_duration_seconds,
        waveform_json=json.dumps(req.waveform_amplitudes) if req.waveform_amplitudes else None,
        media_path=req.media_path,
        tamper_sha256=req.tamper_sha256,
        watermark_meta=req.watermark_meta,
        latitude=req.latitude,
        longitude=req.longitude,
        location_label=req.location_label,
        ttl_seconds=req.ttl_seconds,
        expires_at=req.expires_at,
    )
    db.add(msg)
    await db.commit()
    await db.refresh(msg)

    response = _to_message_response(msg)
    await ws_manager.broadcast(f"room:{room_id}", response.model_dump(mode="json"))
    return response


@router.websocket("/ws/rooms/{room_id}")
async def room_websocket(websocket: WebSocket, room_id: str, token: str):
    try:
        decode_token(token)
    except Exception:
        await websocket.close(code=1008)
        return

    channel = f"room:{room_id}"
    await ws_manager.connect(channel, websocket)
    try:
        while True:
            await websocket.receive_text()
    except WebSocketDisconnect:
        ws_manager.disconnect(channel, websocket)

import uuid
from datetime import datetime, timezone
from fastapi import APIRouter, Depends, WebSocket, WebSocketDisconnect
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from ..database import get_db
from ..models import AuditLog, FleetCommand, FleetTelemetry, User
from ..schemas import BroadcastAlertRequest, FleetCommandCreate, FleetTelemetryUpsert
from ..security import decode_token, get_current_user, require_admin
from ..ws_manager import ws_manager

router = APIRouter(tags=["Fleet & Monitoring"])


@router.post("/api/v1/fleet/telemetry")
async def upsert_telemetry(
    req: FleetTelemetryUpsert,
    _: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    now = datetime.now(timezone.utc)
    res = await db.execute(select(FleetTelemetry).where(FleetTelemetry.device_id == req.device_id))
    record = res.scalar_one_or_none()
    if record is None:
        record = FleetTelemetry(**req.model_dump(), last_updated=now)
        db.add(record)
    else:
        for k, v in req.model_dump().items():
            setattr(record, k, v)
        record.last_updated = now
    await db.commit()

    payload = {**req.model_dump(), "last_updated": now.isoformat()}
    await ws_manager.broadcast("fleet:telemetry", payload)
    return payload


@router.get("/api/v1/fleet/telemetry")
async def list_fleet_telemetry(_: User = Depends(require_admin), db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(FleetTelemetry).order_by(FleetTelemetry.last_updated.desc()))
    return [
        {
            "device_id": t.device_id,
            "observer_name": t.observer_name,
            "station_name": t.station_name,
            "latitude": t.latitude,
            "longitude": t.longitude,
            "is_mic_active": t.is_mic_active,
            "is_camera_active": t.is_camera_active,
            "live_audio_level": t.live_audio_level,
            "is_lost_mode": t.is_lost_mode,
            "battery_level": t.battery_level,
            "last_updated": t.last_updated.isoformat(),
        }
        for t in result.scalars().all()
    ]


@router.post("/api/v1/fleet/commands", status_code=201)
async def send_fleet_command(
    req: FleetCommandCreate,
    admin: User = Depends(require_admin),
    db: AsyncSession = Depends(get_db),
):
    cmd = FleetCommand(
        id=f"cmd_{uuid.uuid4().hex[:12]}",
        device_id=req.device_id,
        action=req.action,
        justification=req.justification,
        issued_by=admin.id,
    )
    db.add(cmd)
    db.add(
        AuditLog(
            id=f"aud_{uuid.uuid4().hex[:12]}",
            actor_id=admin.id,
            action=req.action,
            target=req.device_id,
            details=req.justification,
        )
    )
    await db.commit()

    payload = {
        "id": cmd.id,
        "device_id": cmd.device_id,
        "action": cmd.action,
        "justification": cmd.justification,
        "issued_by": cmd.issued_by,
        "created_at": cmd.created_at.isoformat(),
    }
    await ws_manager.broadcast(f"commands:{req.device_id}", payload)
    return payload


@router.get("/api/v1/fleet/commands/{device_id}")
async def get_latest_device_command(
    device_id: str,
    _: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    res = await db.execute(
        select(FleetCommand)
        .where(FleetCommand.device_id == device_id)
        .order_by(FleetCommand.created_at.desc())
        .limit(1)
    )
    cmd = res.scalar_one_or_none()
    if cmd is None:
        return None
    return {
        "id": cmd.id,
        "device_id": cmd.device_id,
        "action": cmd.action,
        "justification": cmd.justification,
        "issued_by": cmd.issued_by,
        "acknowledged": cmd.acknowledged,
        "created_at": cmd.created_at.isoformat(),
    }


@router.get("/api/v1/fleet/commands/{device_id}/pending")
async def get_pending_device_commands(
    device_id: str,
    _: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    res = await db.execute(
        select(FleetCommand)
        .where(FleetCommand.device_id == device_id, FleetCommand.acknowledged.is_(False))
        .order_by(FleetCommand.created_at.asc())
    )
    return [
        {
            "id": cmd.id,
            "device_id": cmd.device_id,
            "action": cmd.action,
            "justification": cmd.justification,
            "issued_by": cmd.issued_by,
            "created_at": cmd.created_at.isoformat(),
        }
        for cmd in res.scalars().all()
    ]


@router.post("/api/v1/fleet/commands/{command_id}/ack")
async def acknowledge_command(
    command_id: str,
    _: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    res = await db.execute(select(FleetCommand).where(FleetCommand.id == command_id))
    cmd = res.scalar_one_or_none()
    if cmd is not None:
        cmd.acknowledged = True
        await db.commit()
    return {"status": "acknowledged", "command_id": command_id}


@router.post("/api/v1/fleet/broadcast", status_code=201)
async def broadcast_emergency_alert(
    req: BroadcastAlertRequest,
    admin: User = Depends(require_admin),
    db: AsyncSession = Depends(get_db),
):
    payload = {
        "id": f"brd_{uuid.uuid4().hex[:12]}",
        "title": req.title,
        "message": req.message,
        "severity": req.severity,
        "issued_by": admin.name,
        "created_at": datetime.now(timezone.utc).isoformat(),
    }
    db.add(
        AuditLog(
            id=f"aud_{uuid.uuid4().hex[:12]}",
            actor_id=admin.id,
            action="BROADCAST_ALERT",
            target="ALL_NODES",
            details=f"{req.title}: {req.message}",
        )
    )
    await db.commit()
    await ws_manager.broadcast("fleet:broadcast", payload)
    return payload


@router.websocket("/ws/broadcast")
async def broadcast_websocket(websocket: WebSocket, token: str):
    try:
        decode_token(token)
    except Exception:
        await websocket.close(code=1008)
        return

    await ws_manager.connect("fleet:broadcast", websocket)
    try:
        while True:
            await websocket.receive_text()
    except WebSocketDisconnect:
        ws_manager.disconnect("fleet:broadcast", websocket)


@router.websocket("/ws/fleet")
async def fleet_websocket(websocket: WebSocket, token: str):
    try:
        claims = decode_token(token)
        if claims.get("role") != "admin":
            await websocket.close(code=1008)
            return
    except Exception:
        await websocket.close(code=1008)
        return

    await ws_manager.connect("fleet:telemetry", websocket)
    try:
        while True:
            await websocket.receive_text()
    except WebSocketDisconnect:
        ws_manager.disconnect("fleet:telemetry", websocket)


@router.websocket("/ws/commands/{device_id}")
async def commands_websocket(websocket: WebSocket, device_id: str, token: str):
    try:
        decode_token(token)
    except Exception:
        await websocket.close(code=1008)
        return

    channel = f"commands:{device_id}"
    await ws_manager.connect(channel, websocket)
    try:
        while True:
            await websocket.receive_text()
    except WebSocketDisconnect:
        ws_manager.disconnect(channel, websocket)

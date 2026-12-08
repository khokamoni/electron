import uuid
from fastapi import APIRouter, Depends, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from ..database import get_db
from ..models import DuressAlert, IncidentReport, User
from ..schemas import DuressAlertCreate, IncidentReportCreate
from ..security import get_current_user, require_admin

router = APIRouter(prefix="/api/v1", tags=["Incidents & Duress"])


@router.post("/incidents", status_code=status.HTTP_201_CREATED)
async def create_incident(
    req: IncidentReportCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    report = IncidentReport(
        id=req.id or f"inc_{uuid.uuid4().hex[:12]}",
        title=req.title,
        description=req.description,
        category=req.category,
        severity=req.severity,
        reporter_id=current_user.id,
        reporter_name=current_user.name,
        polling_station=req.polling_station,
        latitude=req.latitude,
        longitude=req.longitude,
        tamper_sha256=req.tamper_sha256,
        has_photo_evidence=req.has_photo_evidence,
        is_dispatched=req.is_dispatched,
    )
    db.add(report)
    await db.commit()
    return {"id": report.id, "status": "recorded"}


@router.get("/incidents")
async def list_incidents(_: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(IncidentReport).order_by(IncidentReport.created_at.desc()))
    return [
        {
            "id": r.id,
            "title": r.title,
            "description": r.description,
            "category": r.category,
            "severity": r.severity,
            "reporter_id": r.reporter_id,
            "reporter_name": r.reporter_name,
            "polling_station": r.polling_station,
            "latitude": r.latitude,
            "longitude": r.longitude,
            "tamper_sha256": r.tamper_sha256,
            "has_photo_evidence": r.has_photo_evidence,
            "is_dispatched": r.is_dispatched,
            "created_at": r.created_at.isoformat(),
        }
        for r in result.scalars().all()
    ]


@router.post("/duress", status_code=status.HTTP_201_CREATED)
async def record_duress_alert(
    req: DuressAlertCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    alert = DuressAlert(
        id=f"dur_{uuid.uuid4().hex[:12]}",
        device_id=req.device_id,
        user_id=current_user.id,
        latitude=req.latitude,
        longitude=req.longitude,
        station_name=req.station_name,
    )
    db.add(alert)
    await db.commit()
    return {"id": alert.id, "status": "ACTIVE_DURESS"}


@router.get("/duress")
async def list_duress_alerts(_: User = Depends(require_admin), db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(DuressAlert).order_by(DuressAlert.created_at.desc()))
    return [
        {
            "id": a.id,
            "device_id": a.device_id,
            "user_id": a.user_id,
            "latitude": a.latitude,
            "longitude": a.longitude,
            "station_name": a.station_name,
            "status": a.status,
            "created_at": a.created_at.isoformat(),
        }
        for a in result.scalars().all()
    ]

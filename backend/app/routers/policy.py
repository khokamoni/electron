import uuid
from datetime import datetime, timezone
from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from ..database import get_db
from ..models import AuditLog, EnterprisePolicy, User
from ..schemas import EnterprisePolicyUpdate
from ..security import get_current_user, require_admin

router = APIRouter(prefix="/api/v1", tags=["Policy & Audit"])


@router.get("/policy")
async def get_enterprise_policy(_: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    res = await db.execute(select(EnterprisePolicy).where(EnterprisePolicy.id == "global_policy"))
    policy = res.scalar_one_or_none()
    if policy is None:
        policy = EnterprisePolicy(id="global_policy")
        db.add(policy)
        await db.commit()
        await db.refresh(policy)
    return {
        "is_camera_enabled": policy.is_camera_enabled,
        "is_mic_enabled": policy.is_mic_enabled,
        "is_location_enabled": policy.is_location_enabled,
        "is_voice_calling_enabled": policy.is_voice_calling_enabled,
        "is_video_calling_enabled": policy.is_video_calling_enabled,
        "is_group_chat_enabled": policy.is_group_chat_enabled,
        "is_background_keep_alive_required": policy.is_background_keep_alive_required,
        "updated_by": policy.updated_by,
        "last_sync": policy.last_sync.isoformat(),
    }


@router.put("/policy")
async def update_enterprise_policy(
    req: EnterprisePolicyUpdate,
    admin: User = Depends(require_admin),
    db: AsyncSession = Depends(get_db),
):
    now = datetime.now(timezone.utc)
    res = await db.execute(select(EnterprisePolicy).where(EnterprisePolicy.id == "global_policy"))
    policy = res.scalar_one_or_none()
    if policy is None:
        policy = EnterprisePolicy(id="global_policy", **req.model_dump(), updated_by=admin.id, last_sync=now)
        db.add(policy)
    else:
        for k, v in req.model_dump().items():
            setattr(policy, k, v)
        policy.updated_by = admin.id
        policy.last_sync = now

    db.add(
        AuditLog(
            id=f"aud_{uuid.uuid4().hex[:12]}",
            actor_id=admin.id,
            action="POLICY_UPDATED",
            target="global_policy",
            details=f"Admin '{admin.name}' updated enterprise MDM policy.",
        )
    )
    await db.commit()
    return {"status": "updated", "last_sync": now.isoformat()}


@router.get("/audit-logs")
async def list_audit_logs(_: User = Depends(require_admin), db: AsyncSession = Depends(get_db)):
    res = await db.execute(select(AuditLog).order_by(AuditLog.created_at.desc()).limit(200))
    return [
        {
            "id": a.id,
            "actor_id": a.actor_id,
            "action": a.action,
            "target": a.target,
            "details": a.details,
            "created_at": a.created_at.isoformat(),
        }
        for a in res.scalars().all()
    ]

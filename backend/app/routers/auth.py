import uuid
from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession
from ..database import get_db
from ..models import AuditLog, DuressAlert, User
from ..schemas import (
    BootstrapAdminRequest,
    LoginResponse,
    PinLoginRequest,
    ResetPinRequest,
    UserCreateRequest,
    UserResponse,
)
from ..security import (
    create_access_token,
    generate_safety_number,
    generate_salt,
    hash_pin,
    require_admin,
    verify_pin,
)

router = APIRouter(prefix="/api/v1/auth", tags=["Authentication & Users"])


def _to_user_response(u: User) -> UserResponse:
    return UserResponse(
        id=u.id,
        name=u.name,
        entity=u.entity,
        station_id=u.station_id,
        account_type=u.account_type,
        safety_number=u.safety_number,
        is_active=u.is_active,
        created_at=u.created_at,
    )


async def _pin_collides(db: AsyncSession, pin: str, duress_pin: str | None) -> bool:
    result = await db.execute(select(User).where(User.is_active.is_(True)))
    for existing in result.scalars().all():
        if verify_pin(pin, existing.pin_salt, existing.pin_hash):
            return True
        if existing.duress_pin_hash and verify_pin(pin, existing.pin_salt, existing.duress_pin_hash):
            return True
        if duress_pin:
            if verify_pin(duress_pin, existing.pin_salt, existing.pin_hash):
                return True
            if existing.duress_pin_hash and verify_pin(duress_pin, existing.pin_salt, existing.duress_pin_hash):
                return True
    return False


@router.get("/status")
async def auth_status(db: AsyncSession = Depends(get_db)):
    count_res = await db.execute(select(func.count()).select_from(User))
    return {"initialized": (count_res.scalar() or 0) > 0}


@router.post("/bootstrap-admin", response_model=UserResponse, status_code=status.HTTP_201_CREATED)
async def bootstrap_first_admin(req: BootstrapAdminRequest, db: AsyncSession = Depends(get_db)):
    count_res = await db.execute(select(func.count()).select_from(User))
    if (count_res.scalar() or 0) > 0:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="System already provisioned. New PINs can only be created inside the Admin Panel.",
        )
    if req.duress_pin and req.duress_pin == req.pin:
        raise HTTPException(status_code=400, detail="Duress PIN must differ from Admin PIN.")

    user_id = f"usr_{uuid.uuid4().hex[:12]}"
    salt = generate_salt()
    user = User(
        id=user_id,
        name=req.name.strip(),
        entity=req.entity.strip(),
        station_id=req.entity.strip(),
        account_type="admin",
        pin_salt=salt,
        pin_hash=hash_pin(req.pin, salt),
        duress_pin_hash=hash_pin(req.duress_pin, salt) if req.duress_pin else None,
        safety_number=generate_safety_number(user_id, req.entity),
    )
    db.add(user)
    db.add(
        AuditLog(
            id=f"aud_{uuid.uuid4().hex[:12]}",
            actor_id=user_id,
            action="BOOTSTRAP_ADMIN",
            target=user_id,
            details=f"Initial Admin '{user.name}' provisioned for '{user.entity}'.",
        )
    )
    await db.commit()
    await db.refresh(user)
    return _to_user_response(user)


@router.post("/login", response_model=LoginResponse)
async def login_with_pin(req: PinLoginRequest, db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(User).where(User.is_active.is_(True)))
    users = result.scalars().all()

    for user in users:
        if user.duress_pin_hash and verify_pin(req.pin, user.pin_salt, user.duress_pin_hash):
            alert = DuressAlert(
                id=f"dur_{uuid.uuid4().hex[:12]}",
                device_id=req.device_id,
                user_id=user.id,
                latitude=req.latitude,
                longitude=req.longitude,
                station_name=req.station_name or user.entity,
            )
            db.add(alert)
            await db.commit()
            token = create_access_token(user, duress=True)
            return LoginResponse(access_token=token, duress=True, user=_to_user_response(user))

        if verify_pin(req.pin, user.pin_salt, user.pin_hash):
            user.last_seen = datetime.now(timezone.utc)
            await db.commit()
            token = create_access_token(user, duress=False)
            return LoginResponse(access_token=token, duress=False, user=_to_user_response(user))

    raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid security PIN")


@router.post("/users", response_model=UserResponse, status_code=status.HTTP_201_CREATED)
async def create_user_by_admin(
    req: UserCreateRequest,
    admin: User = Depends(require_admin),
    db: AsyncSession = Depends(get_db),
):
    if req.duress_pin and req.duress_pin == req.pin:
        raise HTTPException(status_code=400, detail="Duress PIN must differ from Access PIN.")

    if await _pin_collides(db, req.pin, req.duress_pin):
        raise HTTPException(status_code=409, detail="PIN is already assigned to another user.")

    user_id = f"usr_{uuid.uuid4().hex[:12]}"
    salt = generate_salt()
    user = User(
        id=user_id,
        name=req.name.strip(),
        entity=req.entity.strip(),
        station_id=req.station_id.strip() or req.entity.strip(),
        account_type=req.account_type,
        pin_salt=salt,
        pin_hash=hash_pin(req.pin, salt),
        duress_pin_hash=hash_pin(req.duress_pin, salt) if req.duress_pin else None,
        safety_number=generate_safety_number(user_id, req.entity),
    )
    db.add(user)
    db.add(
        AuditLog(
            id=f"aud_{uuid.uuid4().hex[:12]}",
            actor_id=admin.id,
            action="USER_CREATED",
            target=user_id,
            details=f"Admin '{admin.name}' created {req.account_type} user '{user.name}' ({user.entity}).",
        )
    )
    await db.commit()
    await db.refresh(user)
    return _to_user_response(user)


@router.get("/users", response_model=list[UserResponse])
async def list_users(
    _: User = Depends(require_admin),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(select(User).where(User.is_active.is_(True)).order_by(User.created_at.asc()))
    return [_to_user_response(u) for u in result.scalars().all()]


@router.delete("/users/{user_id}", status_code=status.HTTP_204_NO_CONTENT)
async def revoke_user(
    user_id: str,
    admin: User = Depends(require_admin),
    db: AsyncSession = Depends(get_db),
):
    if user_id == admin.id:
        raise HTTPException(status_code=400, detail="Cannot revoke your own active Admin account.")

    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if user is None:
        raise HTTPException(status_code=404, detail="User not found.")

    user.is_active = False
    db.add(
        AuditLog(
            id=f"aud_{uuid.uuid4().hex[:12]}",
            actor_id=admin.id,
            action="USER_REVOKED",
            target=user_id,
            details=f"Admin '{admin.name}' revoked access for '{user.name}'.",
        )
    )
    await db.commit()


@router.post("/users/{user_id}/reset-pin", response_model=UserResponse)
async def reset_user_pin(
    user_id: str,
    req: ResetPinRequest,
    admin: User = Depends(require_admin),
    db: AsyncSession = Depends(get_db),
):
    if req.new_duress_pin and req.new_duress_pin == req.new_pin:
        raise HTTPException(status_code=400, detail="Duress PIN must differ from Access PIN.")

    result = await db.execute(select(User).where(User.id == user_id, User.is_active.is_(True)))
    user = result.scalar_one_or_none()
    if user is None:
        raise HTTPException(status_code=404, detail="Active user not found.")

    if await _pin_collides(db, req.new_pin, req.new_duress_pin):
        raise HTTPException(status_code=409, detail="PIN is already assigned to another user.")

    user.pin_hash = hash_pin(req.new_pin, user.pin_salt)
    if req.new_duress_pin is not None:
        user.duress_pin_hash = hash_pin(req.new_duress_pin, user.pin_salt)

    db.add(
        AuditLog(
            id=f"aud_{uuid.uuid4().hex[:12]}",
            actor_id=admin.id,
            action="USER_PIN_RESET",
            target=user_id,
            details=f"Admin '{admin.name}' reset PIN for '{user.name}'.",
        )
    )
    await db.commit()
    await db.refresh(user)
    return _to_user_response(user)

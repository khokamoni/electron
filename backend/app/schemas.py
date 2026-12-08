from datetime import datetime
from typing import Literal
from pydantic import BaseModel, Field


class UserCreateRequest(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    entity: str = Field(min_length=1, max_length=160)
    station_id: str = ""
    account_type: Literal["admin", "exitNode"] = "exitNode"
    pin: str = Field(pattern=r"^\d{4}$")
    duress_pin: str | None = Field(default=None, pattern=r"^\d{4}$")


class BootstrapAdminRequest(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    entity: str = Field(min_length=1, max_length=160)
    pin: str = Field(pattern=r"^\d{4}$")
    duress_pin: str | None = Field(default=None, pattern=r"^\d{4}$")


class PinLoginRequest(BaseModel):
    pin: str = Field(pattern=r"^\d{4}$")
    device_id: str = "DEV-UNKNOWN"
    latitude: float | None = None
    longitude: float | None = None
    station_name: str | None = None


class UserResponse(BaseModel):
    id: str
    name: str
    entity: str
    station_id: str
    account_type: str
    safety_number: str
    is_active: bool
    created_at: datetime


class LoginResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    duress: bool = False
    user: UserResponse


class ChatMessageCreate(BaseModel):
    id: str | None = None
    type: str = "text"
    content: str
    is_encrypted: bool = True
    voice_duration_seconds: int | None = None
    waveform_amplitudes: list[float] | None = None
    media_path: str | None = None
    tamper_sha256: str | None = None
    watermark_meta: str | None = None
    latitude: float | None = None
    longitude: float | None = None
    location_label: str | None = None
    ttl_seconds: int | None = None
    expires_at: datetime | None = None


class ChatMessageResponse(BaseModel):
    id: str
    room_id: str
    sender_id: str
    sender_name: str
    type: str
    content: str
    is_encrypted: bool
    timestamp: datetime
    status: str
    voice_duration_seconds: int | None = None
    waveform_amplitudes: list[float] | None = None
    media_path: str | None = None
    tamper_sha256: str | None = None
    watermark_meta: str | None = None
    latitude: float | None = None
    longitude: float | None = None
    location_label: str | None = None
    ttl_seconds: int | None = None
    expires_at: datetime | None = None


class IncidentReportCreate(BaseModel):
    id: str | None = None
    title: str
    description: str
    category: str
    severity: str
    polling_station: str
    latitude: float = 0.0
    longitude: float = 0.0
    tamper_sha256: str
    has_photo_evidence: bool = False
    is_dispatched: bool = False


class DuressAlertCreate(BaseModel):
    device_id: str
    latitude: float | None = None
    longitude: float | None = None
    station_name: str | None = None


class FleetTelemetryUpsert(BaseModel):
    device_id: str
    observer_name: str
    station_name: str
    latitude: float
    longitude: float
    is_mic_active: bool = False
    is_camera_active: bool = False
    live_audio_level: float = 0.0
    is_lost_mode: bool = False
    battery_level: float = 1.0


class FleetCommandCreate(BaseModel):
    device_id: str
    action: str
    justification: str


class ResetPinRequest(BaseModel):
    new_pin: str = Field(pattern=r"^\d{4}$")
    new_duress_pin: str | None = Field(default=None, pattern=r"^\d{4}$")


class BroadcastAlertRequest(BaseModel):
    title: str = Field(min_length=1, max_length=160)
    message: str = Field(min_length=1, max_length=1000)
    severity: str = "critical"


class EnterprisePolicyUpdate(BaseModel):
    is_camera_enabled: bool = True
    is_mic_enabled: bool = True
    is_location_enabled: bool = True
    is_voice_calling_enabled: bool = True
    is_video_calling_enabled: bool = True
    is_group_chat_enabled: bool = True
    is_background_keep_alive_required: bool = True

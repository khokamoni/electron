from contextlib import asynccontextmanager
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from .config import settings
from .database import init_db
from .routers import auth, fleet, incidents, media, policy, rooms


@asynccontextmanager
async def lifespan(_: FastAPI):
    await init_db()
    yield


app = FastAPI(
    title="ElectGuard Self-Hosted API",
    version="1.0.0",
    description="FastAPI + PostgreSQL backend for ElectGuard encrypted comms, RBAC, and fleet MDM.",
    lifespan=lifespan,
)

origins = [o.strip() for o in settings.cors_origins.split(",") if o.strip()]
app.add_middleware(
    CORSMiddleware,
    allow_origins=origins or ["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth.router)
app.include_router(rooms.router)
app.include_router(incidents.router)
app.include_router(fleet.router)
app.include_router(policy.router)
app.include_router(media.router)


@app.get("/health")
async def health_check():
    return {"status": "ok", "service": "electguard-api"}

# ElectGuard Self-Hosted Backend (FastAPI + PostgreSQL)

## Quick Start (Docker Compose)
```bash
cd backend
cp .env.example .env
# Edit .env and set a strong POSTGRES_PASSWORD and JWT_SECRET
docker compose up -d --build
```
The API will be available at `http://localhost:8000` (OpenAPI docs at `http://localhost:8000/docs`).

## Local Development (Without Docker)
```bash
cd backend
python -m venv .venv
# Windows: .venv\Scripts\activate
# Linux/macOS: source .venv/bin/activate
pip install -r requirements.txt
uvicorn app.main:app --reload --port 8000
```

## Key Endpoints
- `POST /api/v1/auth/bootstrap-admin` — First-boot Admin creation (locked after first user).
- `POST /api/v1/auth/login` — PIN login returning JWT + role (`admin` | `exitNode`) and silent duress detection.
- `POST /api/v1/auth/users` — **Admin only** user/PIN creation.
- `GET/POST /api/v1/rooms/{room_id}/messages` + `WS /ws/rooms/{room_id}` — AES-256 encrypted messaging.
- `POST/GET /api/v1/incidents` & `POST/GET /api/v1/duress` — Incident reports & duress alerts.
- `POST/GET /api/v1/fleet/telemetry` & `POST /api/v1/fleet/commands` + `WS /ws/fleet` — Fleet monitoring & remote kill-switches.
- `GET/PUT /api/v1/policy` & `GET /api/v1/audit-logs` — MDM policy & audit trail.

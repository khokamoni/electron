import os
import tempfile
import pytest
from fastapi.testclient import TestClient
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine

# Point database to an isolated temporary SQLite file for fast self-contained tests
_tmp_db = tempfile.NamedTemporaryFile(suffix=".db", delete=False)
_tmp_db.close()
os.environ["DATABASE_URL"] = f"sqlite+aiosqlite:///{_tmp_db.name}"
os.environ["JWT_SECRET"] = "test_secret_key_for_pytest_only_32_chars_min"

from app.main import app  # noqa: E402
from app.database import Base, get_db  # noqa: E402


test_engine = create_async_engine(os.environ["DATABASE_URL"], echo=False)
TestSessionLocal = async_sessionmaker(test_engine, class_=AsyncSession, expire_on_commit=False)


async def override_get_db():
    async with TestSessionLocal() as session:
        yield session


app.dependency_overrides[get_db] = override_get_db


@pytest.fixture(scope="module", autouse=True)
def setup_db():
    import asyncio

    async def _create():
        async with test_engine.begin() as conn:
            await conn.run_sync(Base.metadata.create_all)

    asyncio.run(_create())
    yield
    try:
        os.unlink(_tmp_db.name)
    except OSError:
        pass


def test_full_rbac_and_comms_flow():
    with TestClient(app) as client:
        # 1. Health check & initial uninitialized status
        assert client.get("/health").status_code == 200
        assert client.get("/api/v1/auth/status").json()["initialized"] is False

        # 2. Bootstrap initial Admin
        res = client.post(
            "/api/v1/auth/bootstrap-admin",
            json={"name": "Chief Admin", "entity": "HQ Command", "pin": "1357", "duress_pin": "9999"},
        )
        assert res.status_code == 201
        assert res.json()["account_type"] == "admin"
        assert client.get("/api/v1/auth/status").json()["initialized"] is True

        # 3. Second bootstrap must fail (409)
        res_dup = client.post(
            "/api/v1/auth/bootstrap-admin",
            json={"name": "Rogue", "entity": "Unknown", "pin": "0000"},
        )
        assert res_dup.status_code == 409

        # 4. Login as Admin
        login_admin = client.post("/api/v1/auth/login", json={"pin": "1357"})
        assert login_admin.status_code == 200
        admin_token = login_admin.json()["access_token"]
        assert login_admin.json()["duress"] is False
        admin_headers = {"Authorization": f"Bearer {admin_token}"}

        # 5. Admin creates Exit Node user
        create_exit = client.post(
            "/api/v1/auth/users",
            headers=admin_headers,
            json={
                "name": "Observer 01",
                "entity": "Booth #42A",
                "account_type": "exitNode",
                "pin": "2468",
            },
        )
        assert create_exit.status_code == 201
        assert create_exit.json()["account_type"] == "exitNode"

        # 6. Login as Exit Node user
        login_exit = client.post("/api/v1/auth/login", json={"pin": "2468"})
        assert login_exit.status_code == 200
        exit_token = login_exit.json()["access_token"]
        exit_headers = {"Authorization": f"Bearer {exit_token}"}

        # 7. Exit Node cannot create users or view fleet telemetry (403 Forbidden)
        assert (
            client.post(
                "/api/v1/auth/users",
                headers=exit_headers,
                json={"name": "X", "entity": "Y", "account_type": "admin", "pin": "4444"},
            ).status_code
            == 403
        )
        assert client.get("/api/v1/fleet/telemetry", headers=exit_headers).status_code == 403

        # 8. Exit Node can send & read encrypted messages
        msg_res = client.post(
            "/api/v1/rooms/room_hq_command/messages",
            headers=exit_headers,
            json={"type": "text", "content": "iv123:cipher456", "is_encrypted": True},
        )
        assert msg_res.status_code == 201
        msgs = client.get("/api/v1/rooms/room_hq_command/messages", headers=admin_headers).json()
        assert len(msgs) == 1
        assert msgs[0]["content"] == "iv123:cipher456"

        # 9. Duress PIN triggers silent duress alert
        duress_login = client.post(
            "/api/v1/auth/login",
            json={"pin": "9999", "device_id": "DEV-01", "latitude": 23.81, "longitude": 90.41},
        )
        assert duress_login.status_code == 200
        assert duress_login.json()["duress"] is True
        alerts = client.get("/api/v1/duress", headers=admin_headers).json()
        assert len(alerts) == 1
        assert alerts[0]["device_id"] == "DEV-01"

        # 10. Exit Node sends live telemetry; Admin inspects and sends Remote Hot-Mic & Cam commands
        tel_res = client.post(
            "/api/v1/fleet/telemetry",
            headers=exit_headers,
            json={
                "device_id": "DEV-NODE-42",
                "observer_name": "Observer 01",
                "station_name": "Booth #42A",
                "latitude": 23.8103,
                "longitude": 90.4125,
                "is_mic_active": False,
                "is_camera_active": False,
                "live_audio_level": 0.0,
            },
        )
        assert tel_res.status_code == 200

        fleet_list = client.get("/api/v1/fleet/telemetry", headers=admin_headers).json()
        assert any(d["device_id"] == "DEV-NODE-42" for d in fleet_list)

        # Exit Node cannot issue remote commands (403)
        assert (
            client.post(
                "/api/v1/fleet/commands",
                headers=exit_headers,
                json={"device_id": "DEV-NODE-42", "action": "REMOTE_HOT_MIC_ON", "justification": "Test"},
            ).status_code
            == 403
        )

        # Admin issues Remote Hot-Mic ON command
        cmd_res = client.post(
            "/api/v1/fleet/commands",
            headers=admin_headers,
            json={"device_id": "DEV-NODE-42", "action": "REMOTE_HOT_MIC_ON", "justification": "Remote check"},
        )
        assert cmd_res.status_code == 201
        latest_cmd = client.get("/api/v1/fleet/commands/DEV-NODE-42", headers=exit_headers).json()
        assert latest_cmd["action"] == "REMOTE_HOT_MIC_ON"

        # 11. LiveKit WebRTC token RBAC: Exit Node cannot subscribe to node_stream_*, Admin can
        assert (
            client.post(
                "/api/v1/media/token",
                headers=exit_headers,
                json={"room_name": "node_stream_DEV-NODE-42", "can_publish": False, "can_subscribe": True},
            ).status_code
            == 403
        )
        lk_admin = client.post(
            "/api/v1/media/token",
            headers=admin_headers,
            json={"room_name": "node_stream_DEV-NODE-42", "can_publish": False, "can_subscribe": True},
        )
        assert lk_admin.status_code == 200
        assert "token" in lk_admin.json()

        # 12. Offline command catch-up queue & ACK
        pending = client.get("/api/v1/fleet/commands/DEV-NODE-42/pending", headers=exit_headers).json()
        assert len(pending) == 1
        cmd_id = pending[0]["id"]
        assert client.post(f"/api/v1/fleet/commands/{cmd_id}/ack", headers=exit_headers).status_code == 200
        assert client.get("/api/v1/fleet/commands/DEV-NODE-42/pending", headers=exit_headers).json() == []

        # 13. Admin resets Exit Node PIN (old PIN fails, new PIN succeeds)
        exit_user_id = create_exit.json()["id"]
        reset_res = client.post(
            f"/api/v1/auth/users/{exit_user_id}/reset-pin",
            headers=admin_headers,
            json={"new_pin": "6789"},
        )
        assert reset_res.status_code == 200
        assert client.post("/api/v1/auth/login", json={"pin": "2468"}).status_code == 401
        assert client.post("/api/v1/auth/login", json={"pin": "6789"}).status_code == 200

        # 14. Admin emergency broadcast alert (403 for Exit Node, 201 for Admin)
        assert (
            client.post(
                "/api/v1/fleet/broadcast",
                headers=exit_headers,
                json={"title": "Test", "message": "Denied"},
            ).status_code
            == 403
        )
        assert (
            client.post(
                "/api/v1/fleet/broadcast",
                headers=admin_headers,
                json={"title": "HQ ALERT", "message": "All nodes hold position"},
            ).status_code
            == 201
        )

        # 15. Remote audio recording upload & Admin-only listing/download
        import base64

        fake_audio = base64.b64encode(b"FAKE_AAC_AUDIO_BYTES").decode("ascii")
        rec_res = client.post(
            "/api/v1/media/recordings",
            headers=exit_headers,
            json={"device_id": "DEV-NODE-42", "duration_seconds": 12, "audio_base64": fake_audio},
        )
        assert rec_res.status_code == 201
        rec_id = rec_res.json()["id"]

        assert client.get("/api/v1/media/recordings", headers=exit_headers).status_code == 403
        recs = client.get("/api/v1/media/recordings", headers=admin_headers).json()
        assert any(r["id"] == rec_id for r in recs)

        dl = client.get(f"/api/v1/media/recordings/{rec_id}", headers=admin_headers)
        assert dl.status_code == 200
        assert dl.content == b"FAKE_AAC_AUDIO_BYTES"

        # 16. Remote video+sound recording upload & download
        fake_video = base64.b64encode(b"FAKE_MP4_VIDEO_BYTES").decode("ascii")
        vid_res = client.post(
            "/api/v1/media/recordings",
            headers=exit_headers,
            json={
                "device_id": "DEV-NODE-42",
                "duration_seconds": 8,
                "media_type": "video",
                "camera_lens": "front",
                "media_base64": fake_video,
            },
        )
        assert vid_res.status_code == 201
        assert vid_res.json()["media_type"] == "video"
        assert vid_res.json()["camera_lens"] == "front"
        vid_dl = client.get(f"/api/v1/media/recordings/{vid_res.json()['id']}", headers=admin_headers)
        assert vid_dl.status_code == 200
        assert vid_dl.headers["content-type"].startswith("video/mp4")

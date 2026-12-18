from fastapi.testclient import TestClient

from src.main import app

client = TestClient(app)


def test_root_returns_version():
    res = client.get("/")
    assert res.status_code == 200
    body = res.json()
    assert body["message"] == "hello from ECS on Fargate"
    assert "version" in body


def test_health():
    res = client.get("/health")
    assert res.status_code == 200
    assert res.json() == {"status": "ok"}

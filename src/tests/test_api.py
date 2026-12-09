from fastapi.testclient import TestClient

from src.api.main import app

client = TestClient(app)


def test_health():
    assert client.get("/health").json() == {"status": "ok"}


def test_version():
    assert client.get("/api/version").json()["name"] == "api-cicd-workflows"


def test_score_priority():
    def priority(message):
        return client.post("/api/score", json={"message": message}).json()["priority"]

    assert priority("fix a typo") == "low"
    assert priority("outage in region A") == "medium"
    assert priority("critical outage, urgent rollback!") == "high"


def test_score_rejects_empty_message():
    assert client.post("/api/score", json={"message": ""}).status_code == 422

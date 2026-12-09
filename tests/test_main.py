"""Tests for app/main.py."""

from fastapi.testclient import TestClient

from app import main
from app.main import app

client = TestClient(app)  # calls the app in memory; no server needed


def test_health():
    assert client.get("/health").json() == {"status": "ok"}


def test_version():
    assert client.get("/api/version").json()["name"] == "api-cicd-workflows"


def test_score_priority():
    def priority(message):
        return client.post("/api/score", json={"message": message}).json()["priority"]

    assert priority("fix a typo") == "low"  # 0 urgent words
    assert priority("outage in region A") == "medium"  # 1
    assert priority("critical outage, urgent rollback!") == "high"  # 2+


def test_empty_message_is_rejected():
    assert client.post("/api/score", json={"message": ""}).status_code == 422


def test_feature_flag(tmp_path, monkeypatch):
    def explained():
        body = client.post("/api/score", json={"message": "outage"}, headers={"X-User": "ann"})
        return "explanation" in body.json()

    monkeypatch.setattr(main, "FLAGS_FILE", tmp_path / "flags.json")
    assert not explained()  # no flags file: off
    (tmp_path / "flags.json").write_text('{"explain_score": 100}')
    assert explained()  # on for 100% of users, without restarting the app

from fastapi.testclient import TestClient

from src.api.main import app

client = TestClient(app)


def test_version() -> None:
    response = client.get("/api/version")
    assert response.status_code == 200
    body = response.json()
    assert body["name"] == "api-cicd-workflows"
    assert body["version"] == "1.1.0"
    assert "git_sha" in body

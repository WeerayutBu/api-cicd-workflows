from fastapi.testclient import TestClient

from src.api.main import app

client = TestClient(app)


def test_score_priorities() -> None:
    low = client.post("/api/score", json={"message": "Update documentation typo"})
    assert low.status_code == 200
    assert low.json() == {"priority": "low", "matched_terms": [], "word_count": 3}

    med = client.post("/api/score", json={"message": "Service outage in region A"})
    assert med.status_code == 200
    assert med.json() == {"priority": "medium", "matched_terms": ["outage"], "word_count": 5}

    high = client.post("/api/score", json={"message": "Critical outage requires urgent rollback!"})
    assert high.status_code == 200
    assert high.json() == {
        "priority": "high",
        "matched_terms": ["critical", "outage", "rollback", "urgent"],
        "word_count": 5,
    }


def test_score_rejects_empty_message() -> None:
    bad = client.post("/api/score", json={"message": ""})
    assert bad.status_code == 422

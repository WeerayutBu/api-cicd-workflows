from fastapi import APIRouter
from pydantic import BaseModel, Field

router = APIRouter(prefix="/api", tags=["scoring"])

URGENT_KEYWORDS = frozenset({"outage", "critical", "down", "breach", "rollback", "urgent"})


class ScoreRequest(BaseModel):
    message: str = Field(..., min_length=1, max_length=500)


class ScoreResponse(BaseModel):
    priority: str
    matched_terms: list[str]
    word_count: int


@router.post("/score", response_model=ScoreResponse)
def score_ticket(payload: ScoreRequest) -> ScoreResponse:
    words = [w.strip(".,!?;:()[]{}\"'").lower() for w in payload.message.split()]
    tokens = [w for w in words if w]
    matched = sorted({w for w in tokens if w in URGENT_KEYWORDS})
    priority = "high" if len(matched) >= 2 else "medium" if len(matched) == 1 else "low"
    return ScoreResponse(priority=priority, matched_terms=matched, word_count=len(tokens))

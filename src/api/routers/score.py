from fastapi import APIRouter
from pydantic import BaseModel, Field

router = APIRouter()

URGENT_WORDS = {"critical", "outage", "down", "urgent", "rollback", "breach"}


class Ticket(BaseModel):
    message: str = Field(min_length=1, max_length=500)


@router.post("/api/score")
def score(ticket: Ticket) -> dict:
    words = {w.strip(".,!?").lower() for w in ticket.message.split()}
    matched = sorted(words & URGENT_WORDS)
    priority = ["low", "medium", "high"][min(len(matched), 2)]
    return {"priority": priority, "matched_terms": matched}

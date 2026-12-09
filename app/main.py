"""A tiny ticket API.

The app is deliberately small: this repo exists to show the CI/CD pipeline around it.
"""

import os

from fastapi import FastAPI
from pydantic import BaseModel, Field

app = FastAPI(title="api-cicd-workflows")

# FOCUS: the Dockerfile bakes the commit SHA in at build time,
# so /api/version tells you exactly which build is running.
GIT_SHA = os.getenv("GIT_SHA", "dev")

URGENT_WORDS = {"critical", "outage", "down", "urgent", "rollback", "breach"}


class Ticket(BaseModel):
    # Pydantic rejects an empty or oversized message with 422 before our code runs.
    message: str = Field(min_length=1, max_length=500)


@app.get("/health")
def health() -> dict:
    """Is the server up? The smoke test calls this first."""
    return {"status": "ok"}


@app.get("/api/version")
def version() -> dict:
    return {"name": "api-cicd-workflows", "version": "1.2.0", "git_sha": GIT_SHA}


@app.post("/api/score")
def score(ticket: Ticket) -> dict:
    """Count urgent words: 0 -> low, 1 -> medium, 2 or more -> high."""
    words = {w.strip(".,!?").lower() for w in ticket.message.split()}
    matched = sorted(words & URGENT_WORDS)
    priority = ["low", "medium", "high"][min(len(matched), 2)]
    return {"priority": priority, "matched_terms": matched}

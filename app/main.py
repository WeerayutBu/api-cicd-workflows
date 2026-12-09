"""A tiny ticket API."""

import json
import os
import zlib
from pathlib import Path
from typing import Annotated

from fastapi import FastAPI, Header
from pydantic import BaseModel, Field

app = FastAPI(title="api-cicd-workflows")

# Set by the Dockerfile; shows which build is running.
GIT_SHA = os.getenv("GIT_SHA", "dev")

# Feature flags live in a JSON file, e.g. {"explain_score": 20} = on for 20% of users.
FLAGS_FILE = Path(os.getenv("FLAGS_FILE", "flags.json"))

URGENT_WORDS = {"critical", "outage", "down", "urgent", "rollback", "breach"}


class Ticket(BaseModel):
    # Pydantic rejects an empty or oversized message with 422 before our code runs.
    message: str = Field(min_length=1, max_length=500)


def flag_on(name: str, user: str) -> bool:
    """FOCUS: read on every request, so editing the flags file changes behavior with no redeploy."""
    percent = json.loads(FLAGS_FILE.read_text()).get(name, 0) if FLAGS_FILE.exists() else 0
    return zlib.crc32(user.encode()) % 100 < percent  # the same user always gets the same answer


@app.get("/health")
def health() -> dict:
    """Is the server up? The smoke test calls this first."""
    return {"status": "ok"}


@app.get("/api/version")
def version() -> dict:
    return {"name": "api-cicd-workflows", "version": "1.2.0", "git_sha": GIT_SHA}


@app.post("/api/score")
def score(ticket: Ticket, x_user: Annotated[str, Header()] = "anonymous") -> dict:
    """Count urgent words: 0 -> low, 1 -> medium, 2 or more -> high."""
    words = {w.strip(".,!?").lower() for w in ticket.message.split()}
    matched = sorted(words & URGENT_WORDS)
    result = {"priority": ["low", "medium", "high"][min(len(matched), 2)], "matched_terms": matched}
    if flag_on("explain_score", x_user):
        result["explanation"] = f"{len(matched)} urgent word(s) found"
    return result

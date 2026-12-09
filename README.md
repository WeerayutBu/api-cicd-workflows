# API CI/CD Workflows — End-to-End CI/CD & Terraform Demo

A small **FastAPI** service with a complete **6-stage CI/CD pipeline**: code-smell and security checks, tests with a coverage gate, a container smoke test, **one** immutable image published to **GHCR**, and **Terraform** promotion from **Staging → Production**.

Companion to the blog post [CI/CD — Continuous Integration & Delivery](https://weerayutbu.com/posts/systems/ci-cd/).

## The big picture: build once, promote the same image

CI checks the code and builds **one** image with a fixed `@sha256` digest. CD never rebuilds; it moves that exact image to Staging, then Production.

![CI verifies the diff and builds one immutable @sha256 image; CD smoke-tests it and promotes that exact digest through Staging to Production](docs/build-once-promote.svg)

## The 6 jobs in `.github/workflows/ci.yml`

![Jobs 1 and 2 run in parallel and gate job 3 on every PR; on main, job 4 publishes one @sha256 image, job 5 deploys it to Staging, and job 6 promotes the same digest to Production](docs/pipeline-dag.svg)

The same flow as an interactive diagram (GitHub renders it):

```mermaid
flowchart LR
    PR([Push or Pull Request]) --> J1
    PR --> J2

    subgraph CI["CI · runs on every PR and on main"]
        J1["1 · Lint, code smells & IaC<br/>ruff · bandit · terraform validate"]
        J2["2 · Unit & contract tests<br/>pytest, coverage ≥ 90%"]
        J3["3 · Container smoke test<br/>non-root image, curl /health"]
        J1 --> J3
        J2 --> J3
    end

    J3 -->|merge to main| J4

    subgraph CD["CD · main only"]
        J4["4 · Publish to GHCR<br/>build once → @sha256 digest"]
        J5["5 · Deploy Staging<br/>terraform apply + smoke test"]
        J6["6 · Promote Production<br/>same @sha256, no rebuild"]
        J4 --> J5 --> J6
    end

    J1 -. fail .-> FIX([Fix on branch])
    J2 -. fail .-> FIX
    J3 -. fail .-> FIX
    J6 -. health drops .-> RB([Re-apply previous digest])
```

| Job | Runs on | What it checks | Fails when |
| --- | --- | --- | --- |
| **1 · Lint, code smells & IaC** | PR + `main` | `ruff format --check`, `ruff check` (bugbear, complexity ≤ 8, Bandit security), `terraform fmt`/`validate` | Bad formatting, risky code, invalid Terraform |
| **2 · Unit & contract tests** | PR + `main` | `pytest --cov-fail-under=90` | A test fails or coverage drops below 90% |
| **3 · Container smoke test** | PR + `main` | Builds the image and calls `/health`, `/api/version`, `POST /api/score` | The container won't start or an endpoint is wrong |
| **4 · Publish to GHCR** | `main` | Pushes the image **once** and outputs its `@sha256` digest | Build or push fails |
| **5 · Deploy Staging** | `main` | `terraform apply` with that digest, then pulls it and smoke-tests again | Terraform rejects the ref or smoke test fails |
| **6 · Promote Production** | `main` | `terraform apply` with the **same** digest; writes a rollback command to the job summary | Terraform apply fails |

## How one request flows through the app

```mermaid
sequenceDiagram
    participant C as Client
    participant A as FastAPI (src/api)
    participant S as score router
    C->>A: POST /api/score {"message": "Critical outage"}
    A->>S: validate body (Pydantic, 1–500 chars)
    alt invalid body
        S-->>C: 422 Unprocessable Entity
    else valid
        S->>S: count urgent keywords
        S-->>C: 200 {"priority": "high", "matched_terms": [...]}
    end
```

## Guardrails worth copying

- **Never deploy `:latest`.** `infra/main.tf` rejects any `image_ref` that is not pinned to a `:sha-…` tag or an `@sha256:` digest, so a mutable tag fails at `terraform plan`.
- **Keep test tools out of production.** `requirements.txt` holds only runtime packages; `pytest`, `httpx`, and `ruff` live in `requirements-dev.txt`.
- **Run as non-root.** The image runs as `UID 10001` and has a built-in `HEALTHCHECK`.
- **Cancel stale PR runs, never `main`.** `concurrency` cancels superseded PR runs but lets `main` deployments finish.

## Project layout

```text
.github/workflows/ci.yml   6-job pipeline (jobs 1–3 on PRs, 4–6 on main)
infra/main.tf              Terraform release module (rejects :latest)
scripts/smoke_test.sh      Starts the container and probes the endpoints
src/api/                   FastAPI app: health, version, score
src/tests/                 Pytest suite (100% coverage, 90% gate)
docs/                      Pipeline diagrams used in this README
Dockerfile                 Non-root python:3.12-slim image + HEALTHCHECK
pyproject.toml             Pytest and Ruff rules
Makefile                   make lint · test · tf-check · smoke
```

## Run it locally

```bash
make install     # runtime + dev dependencies
make lint        # formatting, code smells, security rules
make test        # pytest with the 90% coverage gate
make tf-check    # terraform fmt, init, validate, and a staging plan
make smoke       # build the image and run the HTTP smoke test
```

## Endpoints

- `GET /health` — `{"status": "ok", "environment": "staging"}`
- `GET /api/version` — service name, version, and the baked-in `git_sha`
- `POST /api/score` — scores a ticket message as `high` / `medium` / `low` (`422` if the message is empty)

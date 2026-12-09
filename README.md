# api-cicd-workflows

A tiny FastAPI service with a 6-step CI/CD pipeline on GitHub Actions.

**The one idea:** CI checks the code and builds the Docker image **once**. CD never rebuilds. It deploys that exact image (pinned by its `@sha256` digest) to staging, then to production.

![Jobs 1 and 2 run in parallel and gate job 3 on every PR; on main, job 4 publishes one image, job 5 deploys it to staging, and job 6 promotes the same image to production](docs/pipeline-dag.svg)

## The pipeline

```mermaid
flowchart LR
    PR([push / PR]) --> L[1 · Lint] & T[2 · Test]
    L & T --> S[3 · Smoke test]
    S -->|main only| P[4 · Publish image]
    P -->|"@sha256 digest"| ST[5 · Staging]
    ST --> PROD[6 · Production]
```

| Step | Runs on | Command | What it catches |
| --- | --- | --- | --- |
| 1 · Lint | every PR | `make lint` | Bad formatting, risky code (Bandit), complex functions, invalid Terraform |
| 2 · Test | every PR | `make test` | Broken logic, coverage below 90% |
| 3 · Smoke test | every PR | `make smoke` | Image that won't start, endpoints that answer wrong |
| 4 · Publish | `main` | build + push to GHCR | Outputs the image digest used by steps 5 and 6 |
| 5 · Staging | `main` | `make deploy ENV=staging` | Deploys the digest, then runs the smoke test on it |
| 6 · Production | `main` | `make deploy ENV=production` | Deploys the **same** digest; rollback = deploy the previous one |

CI calls the same `make` targets you run locally, so a green laptop means a green pipeline.

## Guardrails

- **No `:latest`.** `infra/main.tf` rejects any image not pinned by `@sha256`.
- **Non-root container.** The image runs as user `10001`.
- **Test tools stay out of the image.** `requirements.txt` is runtime only; `requirements-dev.txt` adds pytest and ruff.

> Terraform here uses `terraform_data` as a stand-in, so the pipeline runs without cloud credentials. Swap it for a real resource (Cloud Run, ECS) to deploy for real.

## Run it

```bash
make install   # install dependencies
make lint      # ruff + terraform checks
make test      # pytest, fails under 90% coverage
make smoke     # build the image and probe it
make run       # dev server on :8000
```

## API

| Endpoint | Returns |
| --- | --- |
| `GET /health` | `{"status": "ok"}` |
| `GET /api/version` | name, version, and the git SHA baked into the image |
| `POST /api/score` `{"message": "critical outage"}` | `{"priority": "high", "matched_terms": [...]}`, or `422` if empty |

## Layout

```text
.github/workflows/ci.yml   the 6 jobs
Makefile                   lint, test, smoke, deploy
infra/main.tf              release + the @sha256 check
scripts/smoke_test.sh      start the container, curl each endpoint
src/api/                   FastAPI app
src/tests/test_api.py      tests
```

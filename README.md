# API CI/CD Workflows — End-to-End CI/CD & Terraform Demo

Reference **6-stage CI/CD pipeline** pairing **FastAPI**, **Ruff** (code-smell, complexity, and Bandit security gates), **Pytest** (`>= 90%` coverage), a non-root **Docker** image published **once** to **GHCR** by immutable `@sha256` digest, automated **container HTTP smoke probes**, and **Terraform** promotion from **Staging → Production**.

Companion repository for [CI/CD — Continuous Integration & Delivery](https://weerayutbu.com/posts/systems/ci-cd/).

## Six-Stage Pipeline (`.github/workflows/ci.yml`)

```text
[Push / PR]
   ├──► 1. Lint, Code Smells & IaC   (ruff format + bugbear/bandit/complexity + terraform validate)
   └──► 2. Unit & Contract Tests     (pytest >= 90% coverage)
             │
             ▼
        3. Container Build & Smoke   (non-root image + live /health, /api/version, POST /api/score)
             │  (merge to main)
             ▼
        4. Publish Immutable GHCR    (build ONCE -> ghcr.io/weerayutbu/api-cicd-workflows@sha256:...)
             │
             ▼
        5. CD Deploy Staging         (terraform apply -var="image_ref=@sha256:..." + smoke check)
             │
             ▼
        6. CD Promote Production     (promote EXACT @sha256 digest via Terraform + rollback manifest)
```

## Key CI/CD Disciplines Demonstrated

- **Fail fast on code smells & security:** `pyproject.toml` enforces `ruff` rules `E, F, W, I, B` (bugbear), `SIM` (simplify), `UP` (pyupgrade), `C90` (`max-complexity = 8`), and `S` (Bandit security), while `infra/main.tf` rejects mutable `:latest` tags at `terraform plan` time.
- **Runtime vs. dev dependency split:** `requirements.txt` ships only minimal production packages inside the non-root (`UID 10001`) container; `requirements-dev.txt` keeps `pytest`, `httpx`, and `ruff` out of production images.
- **Build once, promote by `@sha256` digest:** Stage 4 outputs the exact OCI digest (`ghcr.io/.../api-cicd-workflows@sha256:...`), and Stages 5 & 6 pass that digest unchanged into Terraform—never rebuilding between Staging and Production.

## Local Quickstart

```bash
make install     # install runtime + dev dependencies
make lint        # ruff format --check + code-smell & security rules
make test        # pytest with >= 90% coverage gate
make tf-check    # terraform fmt, init, validate, and staging plan
make smoke       # build non-root Docker image & run live HTTP smoke tests
```

## Endpoints

- `GET /health` — liveness & target environment (`{"status": "ok", "environment": "staging"}`)
- `GET /api/version` — service name, semantic version, and baked `git_sha`
- `POST /api/score` — validated Pydantic ticket-priority scorer (`200` high/medium/low, `422` invalid)

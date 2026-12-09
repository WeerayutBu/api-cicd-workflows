# api-cicd-workflows

A tiny FastAPI service wrapped in a complete CI/CD pipeline on GitHub Actions.

**What it does:** every pull request is linted, tested, and smoke-tested as a real container. Every merge to `main` builds the image **once**, deploys it to staging, tests it again, then deploys the **same** image to production.

The app itself (a ticket priority scorer) is deliberately tiny. The pipeline around it is the point.

## The components

![Seven components: the app and its tests; the Dockerfile and smoke test that package and check it; ci.yml and Terraform that ship it; and the Makefile that ties every step together](docs/components.svg)

| # | File | Role | Read this part |
| --- | --- | --- | --- |
| 1 | `app/main.py` | The API: `/health`, `/api/version`, `/api/score` | `score()` — the only real logic |
| 2 | `tests/test_main.py` | Unit tests, run in memory | `test_score_priority` |
| 3 | `Dockerfile` | Packages the app as a non-root image | `ARG GIT_SHA`, `USER 10001` |
| 4 | `scripts/smoke_test.sh` | Starts the image and curls each endpoint | the three `curl` checks |
| 5 | `.github/workflows/ci.yml` | The 6 jobs | lines marked `FOCUS` in `publish` and `production` |
| 6 | `infra/main.tf` | The deploy target | the `image_ref` validation |
| 7 | `Makefile` | One command per step, used locally and by CI | `smoke` and `deploy` |

Lines worth your attention are marked with a `FOCUS:` comment.

## The pipeline

![Jobs 1 and 2 run in parallel and gate job 3 on every PR; on main, job 4 publishes one image, job 5 deploys it to staging, and job 6 promotes the same image to production](docs/pipeline-dag.svg)

```mermaid
flowchart LR
    PR([push / PR]) --> L[1 · Lint] & T[2 · Test]
    L & T --> S[3 · Smoke test]
    S -->|main only| P[4 · Publish image]
    P -->|"@sha256 digest"| ST[5 · Staging]
    ST --> PROD[6 · Production]
```

| Step | Runs on | Command | Fails when |
| --- | --- | --- | --- |
| 1 · Lint | every PR | `make lint` | Bad formatting, likely bugs, security issues, invalid Terraform |
| 2 · Test | every PR | `make test` | A test fails or coverage drops below 90% |
| 3 · Smoke test | every PR | `make smoke` | The image won't start or an endpoint answers wrong |
| 4 · Publish | `main` | build + push to GHCR | — outputs the image digest for steps 5 and 6 |
| 5 · Staging | `main` | `make deploy ENV=staging` | Deploy fails or the deployed image fails the smoke test |
| 6 · Production | `main` | `make deploy ENV=production` | Deploy fails. Rollback = deploy the previous digest |

## Why it's built this way

- **Build once.** Rebuilding for production could pull different dependencies. Steps 5 and 6 deploy the exact image step 4 built, identified by its `@sha256` digest.
- **No `:latest`.** `infra/main.tf` rejects any image not pinned by digest.
- **Same commands everywhere.** CI only calls `make` targets, so passing locally means passing in CI.

> Terraform uses `terraform_data` as a stand-in so the pipeline runs without cloud credentials. Swap it for a real resource (Cloud Run, ECS) to deploy for real.

## Run it

```bash
make install   # install dependencies
make lint      # step 1
make test      # step 2
make smoke     # step 3 (needs Docker)
make run       # dev server on http://localhost:8000
```

```bash
curl -X POST localhost:8000/api/score -H 'Content-Type: application/json' \
  -d '{"message": "critical outage"}'
# {"priority":"high","matched_terms":["critical","outage"]}
```

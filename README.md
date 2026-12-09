# api-cicd-workflows

A tiny FastAPI service wrapped in a 6-step CI/CD pipeline on GitHub Actions. The app is deliberately small; the pipeline is the point.

**The one idea:** build the Docker image **once**, then deploy that exact image (pinned by its `@sha256` digest) to staging and production. Nothing is rebuilt, so production runs what staging tested.

## Components

![Seven components: the app and its tests; the Dockerfile and smoke test that package and check it; ci.yml and Terraform that ship it; and the Makefile that ties every step together](docs/components.svg)

| # | File | Read this part |
| --- | --- | --- |
| 1 | `app/main.py` | `score()`, the only real logic |
| 2 | `tests/test_main.py` | `test_score_priority` |
| 3 | `Dockerfile` | `ARG GIT_SHA`, `USER 10001` |
| 4 | `scripts/smoke_test.sh` | the three `curl` checks |
| 5 | `.github/workflows/ci.yml` | `FOCUS` lines in `publish` and `production` |
| 6 | `infra/main.tf` | the `image_ref` validation (rejects `:latest`) |
| 7 | `Makefile` | one target per step |

## Pipeline

![Jobs 1 and 2 run in parallel and gate job 3 on every PR; on main, job 4 publishes one image, job 5 deploys it to staging, and job 6 promotes the same image to production](docs/pipeline-dag.svg)

| Step | Runs on | Command | Fails when |
| --- | --- | --- | --- |
| 1 · Lint | every PR | `make lint` | bad style, likely bugs, security issues, invalid Terraform |
| 2 · Test | every PR | `make test` | a test fails or coverage < 90% |
| 3 · Smoke | every PR | `make smoke` | the image won't start or answers wrong |
| 4 · Publish | `main` | build + push to GHCR | — (outputs the digest) |
| 5 · Staging | `main` | `make deploy ENV=staging` | deploy or post-deploy smoke test fails |
| 6 · Production | `main` | `make deploy ENV=production` | deploy fails; roll back by deploying the previous digest |

## Run it

```bash
make install
make run   # http://localhost:8000
curl -X POST localhost:8000/api/score -H 'Content-Type: application/json' \
  -d '{"message": "critical outage"}'
# {"priority":"high","matched_terms":["critical","outage"]}
```

## Try each deployment strategy

`deploy/lab.sh` runs nginx in front of two app versions on your machine (needs Docker). Each strategy is one small nginx file in `deploy/nginx/`.

![nginx proxies to app-blue (v1) and app-green (v2); only the nginx rule changes between strategies](docs/server-layout.svg)

```bash
deploy/lab.sh up                  # app-blue (v1), app-green (v2), nginx on :8080
deploy/lab.sh use green           # Blue/Green: flip all traffic; `use blue` rolls back
deploy/lab.sh use canary          # Canary: ~5% to v2
deploy/lab.sh hits 100            # count which version answered
deploy/lab.sh use ab              # A/B: header "X-Group: b" sees v2
deploy/lab.sh hits 10 b
echo '{"explain_score": 20}' > deploy/flags/flags.json
deploy/lab.sh users 100           # Feature flag: ~20 of 100 users get the new field, no restart
deploy/lab.sh roll                # Rolling: replace 3 replicas one at a time
deploy/lab.sh down
```

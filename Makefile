# One command per pipeline step. CI runs these same targets,
# so if `make lint test smoke` passes on your laptop, CI will pass too.

IMAGE ?= api-cicd-workflows:local
ENV ?= staging

.PHONY: install run lint test smoke deploy

install:
	pip install -r requirements-dev.txt

run:
	uvicorn app.main:app --reload

# Step 1: code style, likely bugs, security, and Terraform syntax.
lint:
	ruff format --check .
	ruff check .
	terraform -chdir=infra fmt -check
	terraform -chdir=infra init -backend=false -input=false
	terraform -chdir=infra validate

# Step 2: unit tests; fails below 90% coverage.
test:
	pytest --cov=app --cov-fail-under=90

# Step 3: build the real image and check it answers over HTTP.
smoke:
	docker build --build-arg GIT_SHA=$(shell git rev-parse --short HEAD) -t $(IMAGE) .
	scripts/smoke_test.sh $(IMAGE)

# Steps 5 and 6: deploy an image (must be an @sha256 digest) to ENV.
deploy:
	terraform -chdir=infra init -backend=false -input=false
	terraform -chdir=infra apply -auto-approve -var="environment=$(ENV)" -var="image_ref=$(IMAGE)"

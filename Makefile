# One target per pipeline step. CI runs these same targets.

IMAGE ?= api-cicd-workflows:local
ENV ?= staging
TF = terraform -chdir=infra

.PHONY: install run lint test smoke deploy tf-init

install:
	pip install -r requirements-dev.txt

run:
	uvicorn app.main:app --reload

lint: tf-init
	ruff format --check .
	ruff check .
	$(TF) fmt -check
	$(TF) validate

test:
	pytest --cov=app --cov-fail-under=90

smoke:
	docker build --build-arg GIT_SHA=$(shell git rev-parse --short HEAD) -t $(IMAGE) .
	scripts/smoke_test.sh $(IMAGE)

deploy: tf-init
	$(TF) apply -auto-approve -var="environment=$(ENV)" -var="image_ref=$(IMAGE)"

tf-init:
	$(TF) init -backend=false -input=false

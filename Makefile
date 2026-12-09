IMAGE ?= api-cicd-workflows:local
ENV ?= staging

.PHONY: install run lint test smoke deploy

install:
	pip install -r requirements-dev.txt

run:
	uvicorn src.api.main:app --reload

lint:
	ruff format --check .
	ruff check .
	terraform -chdir=infra fmt -check
	terraform -chdir=infra init -backend=false -input=false
	terraform -chdir=infra validate

test:
	pytest --cov=src/api --cov-fail-under=90

smoke:
	docker build --build-arg GIT_SHA=$(shell git rev-parse --short HEAD) -t $(IMAGE) .
	scripts/smoke_test.sh $(IMAGE)

deploy:
	terraform -chdir=infra init -backend=false -input=false
	terraform -chdir=infra apply -auto-approve -var="environment=$(ENV)" -var="image_ref=$(IMAGE)"

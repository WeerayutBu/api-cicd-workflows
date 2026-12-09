.PHONY: install run test lint fmt tf-check docker-build smoke docker-clean clean

SHA ?= $(shell git rev-parse --short=12 HEAD 2>/dev/null || echo local0000000)
IMAGE ?= api-cicd-workflows:sha-$(SHA)

install:
	pip install -r requirements-dev.txt

run:
	uvicorn src.api.main:app --reload

test:
	pytest --cov=src/api --cov-report=term-missing --cov-fail-under=90

lint:
	ruff format --check .
	ruff check .

fmt:
	ruff format .

tf-check:
	terraform -chdir=infra fmt -check
	terraform -chdir=infra init -backend=false
	terraform -chdir=infra validate
	terraform -chdir=infra plan -var="environment=staging" -var="image_ref=ghcr.io/weerayutbu/api-cicd-workflows:sha-1234567890ab"

docker-build:
	docker build --build-arg GIT_SHA=$(SHA) -t $(IMAGE) .

smoke: docker-build
	bash scripts/smoke_test.sh $(IMAGE) staging

docker-clean:
	docker rm -f $$(docker ps -aq --filter ancestor=$(IMAGE)) 2>/dev/null || true
	docker rmi -f $(IMAGE) 2>/dev/null || true

clean:
	find . -type d -name "__pycache__" -exec rm -rf {} +
	find . -type f -name "*.pyc" -delete

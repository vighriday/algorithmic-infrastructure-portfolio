# =============================================================================
# Algorithmic Infrastructure Portfolio — developer commands
# =============================================================================

.DEFAULT_GOAL := help
SHELL := /bin/bash
PY    := python3.11
VENV  := .venv
BIN   := $(VENV)/bin

.PHONY: help install venv lint fmt typecheck test test-fast cov up down logs build clean precommit

help:  ## show this help
	@awk 'BEGIN {FS = ":.*##"; printf "\nUsage:\n  make \033[36m<target>\033[0m\n\nTargets:\n"} /^[a-zA-Z_-]+:.*?##/ { printf "  \033[36m%-14s\033[0m %s\n", $$1, $$2 }' $(MAKEFILE_LIST)

venv:  ## create virtualenv
	$(PY) -m venv $(VENV)
	$(BIN)/pip install --upgrade pip wheel

install: venv  ## install project deps
	$(BIN)/pip install -r requirements.txt
	$(BIN)/pre-commit install

lint:  ## ruff + black --check
	$(BIN)/ruff check src tests
	$(BIN)/black --check src tests

fmt:  ## apply ruff + black
	$(BIN)/ruff check --fix src tests
	$(BIN)/black src tests

typecheck:  ## mypy
	$(BIN)/mypy src

test:  ## full test suite with coverage
	$(BIN)/pytest

test-fast:  ## skip slow/gpu/azure markers
	$(BIN)/pytest -m "not slow and not gpu and not azure" -n auto

cov:  ## open coverage report
	$(BIN)/pytest --cov-report=html && open htmlcov/index.html

up:  ## docker-compose up
	docker compose up -d --build

down:  ## docker-compose down
	docker compose down -v

logs:  ## tail compose logs
	docker compose logs -f

build:  ## build all compose images
	docker compose build

precommit:  ## run all pre-commit hooks
	$(BIN)/pre-commit run --all-files

clean:  ## remove caches + build artifacts
	rm -rf .pytest_cache .ruff_cache .mypy_cache htmlcov coverage.xml
	find . -type d -name __pycache__ -exec rm -rf {} +

# =============================================================================
# Local development helpers for the reusable GitHub Actions workflows.
#
#   make setup               Install act + actionlint, prepare container runtime
#   make lint                Lint all workflows (actionlint + shellcheck if present)
#   make format              Format YAML/Markdown/JSON/... with oxfmt
#   make format-check        Check formatting without changing files
#   make list                List all jobs act can see
#   make clean               Remove local act artifacts/cache
# =============================================================================

SHELL      := /usr/bin/env bash
ACT        := scripts/act.sh
ACTIONLINT ?= $(shell command -v actionlint 2>/dev/null || echo $(HOME)/.local/bin/actionlint)

.PHONY: help setup lint format format-check list clean

help:
	@sed -n '2,9p' Makefile | sed 's/^# \{0,1\}//'

setup:
	scripts/setup-local.sh

lint:
	$(ACTIONLINT) -color

node_modules/.bin/oxfmt: package.json pnpm-lock.yaml pnpm-workspace.yaml
	pnpm install --frozen-lockfile
	@touch $@

format: node_modules/.bin/oxfmt
	pnpm run format

format-check: node_modules/.bin/oxfmt
	pnpm run format:check

list:
	$(ACT) -l

clean:
	rm -rf .act

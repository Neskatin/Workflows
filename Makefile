# =============================================================================
# Local development helpers for the reusable GitHub Actions workflows.
#
#   make setup               Install act + actionlint, prepare container runtime
#   make lint                Lint all workflows (actionlint + shellcheck if present)
#   make format              Format YAML/Markdown/JSON/... with Prettier
#   make format-check        Check formatting without changing files
#   make list                List all jobs act can see
#   make sample-dotnet-pr    Run the .NET sample: PR validation only
#   make sample-dotnet       Run the .NET sample: PR validation + CI build
#   make sample-dotnet-publish   ... + publish to GitHub Packages (needs token!)
#   make sample-angular-pr   Run the Angular sample: PR validation only
#   make sample-angular      Run the Angular sample: PR validation + CI build
#   make sample-angular-publish  ... + publish to GitHub Packages (needs token!)
#   make clean               Remove local act artifacts/cache
#
# Extra act arguments: make sample-dotnet ACT_ARGS="-j build_pr --verbose"
# =============================================================================

SHELL      := /usr/bin/env bash
ACT        := scripts/act.sh
ACTIONLINT ?= $(shell command -v actionlint 2>/dev/null || echo $(HOME)/.local/bin/actionlint)
ACT_ARGS   ?=

DOTNET_WF  := .github/workflows/sample-dotnet.yml
ANGULAR_WF := .github/workflows/sample-angular.yml

.PHONY: help setup lint format format-check list clean \
        sample-dotnet-pr sample-dotnet sample-dotnet-publish \
        sample-angular-pr sample-angular sample-angular-publish

help:
	@sed -n '2,20p' Makefile | sed 's/^# \{0,1\}//'

setup:
	scripts/setup-local.sh

lint:
	$(ACTIONLINT) -color

node_modules/.bin/prettier: package.json package-lock.json
	npm ci --no-fund --no-audit
	@touch $@

format: node_modules/.bin/prettier
	npx prettier --write .

format-check: node_modules/.bin/prettier
	npx prettier --check .

list:
	$(ACT) -l

sample-dotnet-pr:
	$(ACT) workflow_dispatch -W $(DOTNET_WF) --input prValidation=true --input ciBuild=false --input publish=false $(ACT_ARGS)

sample-dotnet:
	$(ACT) workflow_dispatch -W $(DOTNET_WF) --input prValidation=true --input ciBuild=true --input publish=false $(ACT_ARGS)

sample-dotnet-publish:
	$(ACT) workflow_dispatch -W $(DOTNET_WF) --input prValidation=false --input ciBuild=true --input publish=true $(ACT_ARGS)

sample-angular-pr:
	$(ACT) workflow_dispatch -W $(ANGULAR_WF) --input prValidation=true --input ciBuild=false --input publish=false $(ACT_ARGS)

sample-angular:
	$(ACT) workflow_dispatch -W $(ANGULAR_WF) --input prValidation=true --input ciBuild=true --input publish=false $(ACT_ARGS)

sample-angular-publish:
	$(ACT) workflow_dispatch -W $(ANGULAR_WF) --input prValidation=false --input ciBuild=true --input publish=true $(ACT_ARGS)

clean:
	rm -rf .act

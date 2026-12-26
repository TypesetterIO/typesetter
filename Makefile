# Task runner for the typesetter library: checks, tests, the demo, and the CI
# workflow in Docker. Run "make" or "make help" for the target list.

SHELL := /bin/sh
.DEFAULT_GOAL := help

PHP ?= php
COMPOSER ?= composer
WORKFLOW = .github/workflows/ci.yml
ACT_IMAGE = ubuntu-latest=shivammathur/node@sha256:baf5d43568ba172fe0ed0dab5f9e16f91f6c49a42478d0d64069786fa67dac76

# Positional arguments. When the first goal is a passthrough target, the words
# after it become ARGS: "make composer install" runs composer with ARGS=install.
# In that mode the targets inside the "ifndef PASSTHRU" blocks are undefined
# and every extra word resolves to the no-op match-anything rule, so
# "make artisan down" never reaches the down target. After --, a --flag=value
# word reaches make as a variable assignment and is read back from
# MAKEOVERRIDES.
PASSTHRU_TARGETS := test-php
PASSTHRU         := $(filter $(firstword $(MAKECMDGOALS)),$(PASSTHRU_TARGETS))

ifdef PASSTHRU
POSITIONAL := $(wordlist 2,$(words $(MAKECMDGOALS)),$(MAKECMDGOALS))
EATEN_FLAG := $(filter-out --,$(firstword $(MAKEFLAGS)))

ifeq ($(MAKELEVEL),0)
ifneq ($(POSITIONAL),)
ifneq ($(EATEN_FLAG),)
ifeq ($(findstring =,$(EATEN_FLAG)),)
$(error make took "-$(EATEN_FLAG)" as its own option. Put -- before the arguments: make $(PASSTHRU) -- ...)
endif
endif
endif
endif

ARGS := $(strip $(POSITIONAL) $(filter --%,$(MAKEOVERRIDES)))

.PHONY: _force
_force:

Makefile: ;

%: _force
	@:
endif

ifndef PASSTHRU

##@ Help

.PHONY: help
help: ## List the available targets
	@awk 'BEGIN {FS = ":.*## "} \
		/^##@ / { printf "\n%s\n", substr($$0, 5); next } \
		/^[a-zA-Z0-9_-]+:.*## / { printf "  %-16s %s\n", $$1, $$2 }' \
		$(MAKEFILE_LIST)

##@ Setup

.PHONY: install
install: ## Install the Composer dependencies
	$(COMPOSER) install -q --no-ansi --prefer-dist

##@ Checks

.PHONY: ci
ci: lint-github ## Workflow audit, PHP style check, static analysis, tests, in order
	$(COMPOSER) ci

.PHONY: lint
lint: lint-github lint-php ## Every style check, changing no files

.PHONY: lint-github
lint-github: ## Audit the GitHub Actions workflows and Dependabot config
	docker compose --progress quiet -f .tools/compose.yaml run --rm zizmor --quiet .

.PHONY: lint-php
lint-php: ## PHP style check, changing no files
	$(COMPOSER) phpcs -- -n --format=txt

.PHONY: lint-fix
lint-fix: ## Apply the PHP style fixes
	$(COMPOSER) phpcs-fix -- -n --format=txt

.PHONY: analyze
analyze: ## Static analysis
	$(COMPOSER) phpstan -- --no-progress --error-format=raw

endif

##@ Tests

.PHONY: test-php
test-php: ## Run the PHP tests: make test-php tests/Unit/ConfigTest.php | make test-php -- --filter=testFoo
	$(COMPOSER) test -- --no-progress $(ARGS)

ifndef PASSTHRU

.PHONY: test
test: test-php ## Every test suite

.PHONY: coverage
coverage: ## HTML coverage report in coverage/ (needs Xdebug)
	$(COMPOSER) coverage

##@ Tools

.PHONY: demo
demo: ## Generate demo/output.pdf
	$(PHP) demo/run.php

# $(if ...) adds the --matrix option only when PHP_VERSION is set.
.PHONY: ci-docker
ci-docker: ## Run the CI matrix in Docker: make ci-docker | make ci-docker PHP_VERSION=8.4
	act workflow_dispatch -W $(WORKFLOW) -P $(ACT_IMAGE) $(if $(PHP_VERSION),--matrix php:$(PHP_VERSION))

endif

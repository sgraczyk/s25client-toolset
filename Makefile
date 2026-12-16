# Entry points. The game checkout is $S25CLIENT_DIR (default ~/Projects/open-source/s25client).
S25CLIENT_DIR ?= $(HOME)/Projects/open-source/s25client
BUILD ?= $(S25CLIENT_DIR)/build
ifndef JOBS
JOBS := $(shell sysctl -n hw.ncpu 2>/dev/null || nproc 2>/dev/null || echo 8)
endif
export S25CLIENT_DIR BUILD JOBS

.PHONY: help build test preflight change scenario-mines autoplay replay-diff check-presets lint clean-logs

help:
	@echo "make build          configure (if needed) and build the Debug tree"
	@echo "make test           run the unit tests"
	@echo "make preflight      build + test + formatting + branch checks before pushing"
	@echo "make change NAME=x  create feature/x from origin/master"
	@echo "make scenario-mines run the mine deposit scenario (default, 2x, 4x)"
	@echo "make autoplay       replay test on a RelWithDebInfo tree (simulation changes)"
	@echo "make replay-diff    determinism: replays of origin/master and the current build must match"
	@echo "make check-presets  presets/*.ini against the addon ids and options in the checkout"
	@echo "make lint           shellcheck, ruff and luac on this repository"
	@echo "make clean-logs     remove scenario run logs from the temp dir"

build:
	./scripts/configure.sh "$(BUILD)" Debug
	cmake --build "$(BUILD)" -j$(JOBS)

test: build
	ctest --test-dir "$(BUILD)" --output-on-failure -j$(JOBS)

preflight:
	./scripts/preflight.sh

change:
	./scripts/new-change.sh $(NAME)

scenario-mines:
	./scenarios/mine-deposit/run.sh $(SCENARIO_ARGS)

autoplay:
	./scripts/autoplay.sh $(AUTOPLAY_ARGS)

replay-diff:
	./scripts/replay-diff.sh $(REPLAY_DIFF_ARGS)

check-presets:
	./scripts/check-presets.py

lint:
	./scripts/lint.sh

clean-logs:
	rm -rf "$${TMPDIR:-/tmp}"/s25client-scenario-*

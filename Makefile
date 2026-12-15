# Entry points. The game checkout is $S25CLIENT_DIR (default ~/Projects/open-source/s25client).
S25CLIENT_DIR ?= $(HOME)/Projects/open-source/s25client
BUILD ?= $(S25CLIENT_DIR)/build
JOBS ?= 8

.PHONY: help build test preflight change scenario-mines autoplay clean-logs

help:
	@echo "make build          configure (if needed) and build the Debug tree"
	@echo "make test           run the unit tests"
	@echo "make preflight      build + test + formatting + branch checks before pushing"
	@echo "make change NAME=x  create feature/x from origin/master"
	@echo "make scenario-mines run the mine deposit scenario (default, 2x, 4x)"
	@echo "make autoplay       replay test on a RelWithDebInfo tree (simulation changes)"
	@echo "make clean-logs     remove scenario run logs from the temp dir"

build:
	@if [ ! -f "$(BUILD)/CMakeCache.txt" ]; then \
		cmake -S "$(S25CLIENT_DIR)" -B "$(BUILD)" -DCMAKE_BUILD_TYPE=Debug \
			-DRTTR_ENABLE_WERROR=ON -DRTTR_BUNDLE=OFF; \
	fi
	cmake --build "$(BUILD)" -j$(JOBS)

test: build
	ctest --test-dir "$(BUILD)" --output-on-failure -j$(JOBS)

preflight:
	./scripts/preflight.sh

change:
	@test -n "$(NAME)" || { echo "usage: make change NAME=<short-name>"; exit 1; }
	./scripts/new-change.sh "$(NAME)"

scenario-mines:
	./scenarios/mine-deposit/run.sh $(SCENARIO_ARGS)

autoplay:
	S25CLIENT_DIR="$(S25CLIENT_DIR)" ./scripts/autoplay.sh $(AUTOPLAY_ARGS)

clean-logs:
	rm -rf "$${TMPDIR:-/tmp}"/s25client-scenario-* 2>/dev/null || true

# The one interface for humans, agents and CI. `make help` lists it.
# Every target an agent needs is also in project.yaml (commands), and CI
# runs these same targets, so "passes locally" and "passes in CI" agree.

COBC     ?= cobc
COBFLAGS ?= -Wall -Werror
PYTHON   ?= python3
# GnuCOBOL's default C flags repeat -D_FORTIFY_SOURCE and gcc warns about it.
# C17, because in C23 the "()" of the C functions cobc declares takes no arguments.
export COB_CFLAGS ?= -pipe -std=gnu17

BIN      := build/cobsqlpp
APP_SRC  := src/app/COBSQLPP.cbl
LIB_SRC  := $(wildcard src/lib/*.cbl)
RT_SRC   := $(wildcard src/runtime/*.cbl)
RT_OBJ   := $(patsubst %.cbl,build/rt/%.o,$(notdir $(RT_SRC) $(LIB_SRC)))
COPYBOOK := $(wildcard src/copy/*.cpy)
PREFIX   ?= /usr/local

.DEFAULT_GOAL := help
.PHONY: help setup build test test-fast unit property golden db lint format \
        format-check check-architecture check-project check-specs \
        check-standard check-workflows check-tools docs mutation coverage \
        validate eval-list eval-selfcheck report clean update-cutlass \
        sync-agents site site-check install

help: ## list the targets
	@grep -hE '^[a-z-]+( [a-z-]+)*:.*## ' $(MAKEFILE_LIST) | \
	  awk -F':.*## ' '{printf "  make %-22s %s\n", $$1, $$2}'

setup: ## check the toolchain, install what's missing (idempotent)
	@scripts/setup.sh

build: $(BIN) $(RT_OBJ) ## compile build/cobsqlpp and the runtime (build/rt)

$(BIN): $(APP_SRC) $(LIB_SRC) $(COPYBOOK)
	@mkdir -p build
	$(COBC) -x $(COBFLAGS) -I src/copy -o $@ $(APP_SRC) $(LIB_SRC)

build/rt/%.o: src/runtime/%.cbl $(COPYBOOK)
	@mkdir -p build/rt
	$(COBC) -c $(COBFLAGS) -I src/copy -o $@ $<

build/rt/%.o: src/lib/%.cbl $(COPYBOOK)
	@mkdir -p build/rt
	$(COBC) -c $(COBFLAGS) -I src/copy -o $@ $<

install: build ## install cobsql under PREFIX (default /usr/local)
	install -d $(DESTDIR)$(PREFIX)/bin $(DESTDIR)$(PREFIX)/lib/cobsql/rt $(DESTDIR)$(PREFIX)/lib/cobsql/copy
	install bin/cobsql $(DESTDIR)$(PREFIX)/bin/cobsql
	install $(BIN) $(DESTDIR)$(PREFIX)/lib/cobsql/cobsqlpp
	install -m 644 $(RT_OBJ) $(DESTDIR)$(PREFIX)/lib/cobsql/rt
	install -m 644 src/copy/SQLCA.cpy $(DESTDIR)$(PREFIX)/lib/cobsql/copy

test: ## every test suite: unit, property, golden, db
	@scripts/test.sh

test-fast: ## unit, property (fewer cases) and golden: what mutation runs
	@TEST_FAST=1 TEST_TIMEOUT=30 PROP_CASES=$${PROP_CASES:-1000} scripts/test.sh unit property golden

unit property golden db: ## one suite (db: SQLite, and Postgres if it can)
	@scripts/test.sh $@

lint: ## COBOL lint (layout, style, cobc -Werror) and the repo checks
	@scripts/lint.sh

format: ## rewrite sources into the house format
	@$(PYTHON) tools/cobol_fmt.py

format-check: ## fail if make format would change anything
	@$(PYTHON) tools/cobol_fmt.py --check

check-project: ## project.yaml matches its schema and the tree
	@$(PYTHON) tools/project.py

check-architecture: ## the COPY/CALL graph obeys project.yaml
	@mkdir -p build
	@$(PYTHON) tools/check_architecture.py --json build/architecture.json

check-specs: ## every spec test case has a test
	@$(PYTHON) tools/check_specs.py

check-standard: ## the repo meets STANDARD.md (standard.yaml)
	@$(PYTHON) tools/check_standard.py

check-workflows: ## actions pinned to SHAs, least-privilege permissions
	@$(PYTHON) tools/check_workflows.py

check-tools: ## the checks' own tests
	@$(PYTHON) -m unittest discover -s tools/tests -t . -q

docs: ## regenerate generated docs (docs/architecture.mmd)
	@$(PYTHON) tools/check_architecture.py --write-docs

sync-agents: ## regenerate .claude/skills and .claude/agents from their sources
	@$(PYTHON) tools/sync_agents.py

mutation: ## mutation testing of src/lib; fails under quality.mutation.min_score
	@$(PYTHON) tools/mutate.py

coverage: ## line coverage with cobcov (needs Rust and cobol2rust; CI has them)
	@scripts/coverage.sh

site: build ## build the GitHub Pages site into build/site (needs emscripten; Postgres too)
	@site/build.sh

site-check: ## the built page gives the native build's results (needs node)
	@node tests/site/site.mjs

validate: ## every required check, in CI's order; run before every PR
	@scripts/validate.sh

eval-list: ## the agent evaluation tasks
	@$(PYTHON) tools/eval.py list

eval-selfcheck: ## each eval fails before its fix and passes after it
	@$(PYTHON) tools/eval.py selfcheck

report: ## write an agent run report: make report AGENT=... MODEL=... TASK=...
	@$(PYTHON) tools/agent_report.py write

update-cutlass: ## re-vendor cutlass at its newest commit
	@scripts/update-cutlass.sh

clean: ## remove build output
	rm -rf build

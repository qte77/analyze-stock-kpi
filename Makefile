.SILENT:
.ONESHELL:
# With .ONESHELL each recipe runs as one shell script, so without -e only its LAST
# command's exit status counted: `lint_js` swallowed tsc/ESLint failures and
# `make validate` still passed. -e makes every recipe fail on its first error.
.SHELLFLAGS := -ec
.PHONY: \
	setup_uv setup_dev setup_lychee setup_npm_tools \
	lint autofix autofix_js check_types check_complexity lint_md lint_js lint_links \
	test test_cov test_js retest validate \
	run preview preview_local \
	changelog_new changelog_preview changelog_release \
	clean help
.DEFAULT_GOAL := help

VERBOSE ?=
ifndef VERBOSE
  RUFF_QUIET := --quiet
  PYTEST_QUIET := -q --tb=short --no-header
  PYRIGHT_QUIET := > /dev/null
endif

# Override at the CLI to install a pinned lychee build, e.g.:
#   make setup_lychee LYCHEE_URL=https://github.com/lycheeverse/lychee/releases/download/lychee-v0.18.0/lychee-x86_64-unknown-linux-gnu.tar.gz
LYCHEE_URL ?= https://github.com/lycheeverse/lychee/releases/latest/download/lychee-x86_64-unknown-linux-gnu.tar.gz
LYCHEE_BIN ?= $(HOME)/.local/bin/lychee


# MARK: SETUP


setup_uv:  ## Install uv (if missing)
	if command -v uv > /dev/null 2>&1; then
		echo "uv already installed: $$(uv --version)"
	else
		curl --proto '=https' --tlsv1.2 -LsSf https://astral.sh/uv/install.sh | sh
		echo "NOTE: restart your shell or run 'source $$HOME/.local/bin/env'"
	fi

setup_dev: setup_uv  ## uv sync (default groups: dev + test)
	uv sync

setup_lychee:  ## Install lychee link checker (override LYCHEE_URL / LYCHEE_BIN to customize)
	tmp=$$(mktemp -d)
	curl -sSfL $(LYCHEE_URL) | tar xz -C "$$tmp"
	mkdir -p $(dir $(LYCHEE_BIN))
	install -m 755 "$$tmp"/lychee-*/lychee $(LYCHEE_BIN)
	rm -rf "$$tmp"
	echo "lychee version: $$($(LYCHEE_BIN) --version)"

setup_npm_tools:  ## Install npm dev tools (markdownlint-cli, typescript) + ui/ devDeps (vite, eslint, prettier, vitest)
	npm install -gs --ignore-scripts markdownlint-cli typescript
	npm --prefix ui ci --ignore-scripts
	echo "markdownlint version: $$(markdownlint --version)"
	echo "typescript version: $$(tsc --version)"


# MARK: QUALITY


lint:  ## ruff check
	echo "--- lint"
	uv run ruff check $(RUFF_QUIET) .

autofix:  ## ruff format + ruff check --fix
	uv run ruff format $(RUFF_QUIET) . && uv run ruff check --fix $(RUFF_QUIET) .

check_types:  ## pyright type check
	echo "--- check_types"
	uv run pyright src $(PYRIGHT_QUIET)

check_complexity:  ## complexipy cognitive complexity gate (max 10)
	echo "--- check_complexity"
	uv run complexipy src --max-complexity-allowed 10

lint_md:  ## markdownlint *.md (uses .markdownlint.json)
	echo "--- lint_md"
	markdownlint --config .markdownlint.json '**/*.md' \
	  --ignore '.venv/**' --ignore 'results/**' --ignore '**/node_modules/**' \
	  --ignore 'ui/dist/**' --ignore 'changelog.d/**'

lint_js:  ## node --check + tsc JSDoc + ESLint + Prettier + stylelint on ui/ (run from ui/)
	echo "--- lint_js"
	node --check ui/app.js
	npm --prefix ui run typecheck
	npm --prefix ui run lint
	npm --prefix ui run format:check
	npm --prefix ui run lint:css

autofix_js:  ## ESLint --fix + Prettier --write on ui/ (JS counterpart to autofix)
	npm --prefix ui run lint:fix
	npm --prefix ui run format

lint_links:  ## lychee broken-link checker (network — slow; runs in the "Lint MD and Links" CI workflow)
	echo "--- lint_links"
	# --root-dir resolves root-relative links (e.g. ui/index.html's /favicon.svg) to
	# ui/public/, which Vite serves at the site root; it must be an absolute path.
	lychee --config lychee.toml --root-dir "$(CURDIR)/ui/public" .

test:  ## pytest
	echo "--- test"
	uv run pytest $(PYTEST_QUIET)

test_cov:  ## pytest with coverage (--cov-fail-under=0; raise once tests exist)
	echo "--- test_cov"
	uv run pytest --cov=analyze_stock_kpi --cov-fail-under=0 $(PYTEST_QUIET)

test_js:  ## vitest run on ui/tests/ (closes #131; non-trivial units only)
	echo "--- test_js"
	npm --prefix ui test

retest:  ## rerun last failed tests only
	uv run pytest --lf -x

validate:  ## CI gate: lint + check_types + check_complexity + lint_md + lint_js + test_cov + test_js
	set -e
	$(MAKE) -s lint
	$(MAKE) -s check_types
	$(MAKE) -s check_complexity
	$(MAKE) -s lint_md
	$(MAKE) -s lint_js
	$(MAKE) -s test_cov
	$(MAKE) -s test_js


# MARK: RUN


run:  ## run fundamentals (UNIVERSE=qte77-watchlist | TICKERS=AAPL,MSFT | TICKERS_FILE=path | PERIOD=5y | SHOW_SCORES=1)
	uv run python -m analyze_stock_kpi \
	  $(if $(UNIVERSE),--universe $(UNIVERSE)) \
	  $(if $(TICKERS),--tickers $(TICKERS)) \
	  $(if $(TICKERS_FILE),--tickers-file $(TICKERS_FILE)) \
	  $(if $(PERIOD),--period $(PERIOD)) \
	  $(if $(SHOW_SCORES),--show-scores)

# Both previews use Vite's dev server: it mounts ui/public/ (vendored Chart.js,
# favicon, universes.json) at the base path, which a plain http.server does not (#415).
preview:  ## serve ui/ locally on PORT=8000 (data fetched cross-origin from data branch)
	echo "--- preview"
	echo "Dashboard: http://localhost:$${PORT:-8000}/analyze-stock-kpi/  (Ctrl+C to stop)"
	npm --prefix ui run dev -- --port $${PORT:-8000} --strictPort

preview_local:  ## like preview but serves the latest `make run` output (UNIVERSE=qte77-watchlist by default)
	echo "--- preview_local"
	U=$${UNIVERSE:-qte77-watchlist}; \
	LATEST=$$(ls -t results/fundamentals_*.json 2>/dev/null | head -1); \
	if [ -z "$$LATEST" ]; then \
	  echo "No results/fundamentals_*.json found. Run 'make run' first."; exit 1; \
	fi; \
	mkdir -p "results/demo/$$U"; \
	cp "$$LATEST" "results/demo/$$U/$$(date -u +%Y-%m-%d).json"; \
	uv run python scripts/build_demo_manifest.py "results/demo/$$U"
	echo ""
	echo "  Open in browser:  http://localhost:$${PORT:-8000}/analyze-stock-kpi/?base=/analyze-stock-kpi/@fs$(CURDIR)&universe=$$U"
	echo ""
	npm --prefix ui run dev -- --port $${PORT:-8000} --strictPort


# MARK: CHANGELOG


changelog_new:  ## create + stage a new changelog fragment under changelog.d/
	uv run scriv create --add

changelog_preview:  ## preview the assembled release entry without consuming fragments
	uv run scriv print

changelog_release:  ## collect fragments into CHANGELOG.md (VERSION=X.Y.Z required); run before bump-my-version
	test -n "$(VERSION)" || (echo "VERSION required, e.g. make changelog_release VERSION=0.6.0"; exit 2)
	uv run scriv collect --version $(VERSION)


# MARK: CLEAN


clean:  ## remove caches
	rm -rf .pytest_cache .ruff_cache .pyright_cache .coverage htmlcov
	find . -name "__pycache__" -type d -exec rm -rf {} +
	find . -name "*.pyc" -delete


# MARK: HELP


help:  ## show available recipes grouped by section
	echo "Usage: make [recipe] [VERBOSE=1]"
	echo ""
	awk '/^# MARK:/ { \
		section = substr($$0, index($$0, ":")+2); \
		printf "\n\033[1m%s\033[0m\n", section \
	} \
	/^[a-zA-Z0-9_-]+:.*?##/ { \
		helpMessage = match($$0, /## (.*)/); \
		if (helpMessage) { \
			recipe = $$1; \
			sub(/:/, "", recipe); \
			printf "  \033[36m%-14s\033[0m %s\n", recipe, substr($$0, RSTART + 3, RLENGTH) \
		} \
	}' $(MAKEFILE_LIST)

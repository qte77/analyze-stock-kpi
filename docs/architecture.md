# Architecture

High-level sketch of modules + data flow. See [`UserStory.md`](UserStory.md) for *what* this builds; this doc covers *how*.

## Principles

- **Modular**: one responsibility per module, narrow public API, no cross-module reach-around
- **OOP-minimal**: prefer functions; classes only for `pydantic.BaseModel` data containers; no inheritance hierarchies
- **Boundary-validated**: every external payload (CLI args, HTTP responses, library returns) parsed into a pydantic model — invalid data fails loudly at the edge
- **Complexity-budgeted**: ruff `C901` cyclomatic ≤ 10; complexipy cognitive ≤ 10 (`Makefile` `check_complexity`; 11 functions that only exceed it because complexipy 6.x+ also scores comprehensions are baselined in `complexipy-snapshot.json`, which fails the gate if any of them gets worse); both gate `make validate`

## Failure policy at I/O boundaries

Every external boundary carries one of three failure policies. Logged via `logger.exception` / `logger.warning(..., exc_info=True)` for the wrap-* policies; never silent.

- **fail-loud** — raise immediately; failure is a programmer / infrastructure / config problem that silent degradation would hide
- **wrap-degrade** — catch a specific exception class, log a `WARNING`, return a degraded result (`None` / sparse snapshot / cached body); caller continues
- **wrap-continue** — same as wrap-degrade but inside a loop; per-item failures don't abort the batch

| Boundary | File / function | Policy | Notes |
|---|---|---|---|
| SEC ticker registry fetch | `sec.cik_map._fetch_json` | wrap-degrade if cache exists, else fail-loud | network blip + cache present → reuse cache; corrupt cache → invalidate + refetch |
| SEC submissions per CIK | `sec.submissions.fetch_last_filed` | wrap-degrade — drop `sec_last_*` fields | called per-ticker by `enrich_snapshot_sec`; one ticker's SEC failure leaves enrichment as `{}`, snapshot survives |
| SEC XBRL cross-validation | `sec.xbrl.enrich_snapshot_xbrl` | wrap-degrade — drop `sec_*_delta_pct` fields | called per-ticker by `enrich_snapshot_xbrl`; one ticker's XBRL fetch failure (or non-SEC-registered symbol) leaves enrichment as `{}`, snapshot survives |
| CNN F&G fetch | `sentiment._fetch_payload` | wrap-degrade — banner skipped | caller `__main__.main` wraps; rest of run continues |
| yfinance `Ticker.info` | `fundamentals.fetch_fundamentals` | wrap-continue — sparse snapshot | per-ticker `try/except` in `fetch_universe_fundamentals` |
| yfinance batch `download` | `fundamentals._batch_close_prices` | wrap-degrade — every Sortino field `None` for all | network / shape error → returns `None`; `sortino_ratio` + the informational `sortino_3y/5y/10y/20y/30y` windows (and `sortino_custom` when requested) all stay unset per ticker. A ticker the batch returns empty or all-NaN is re-downloaded once in a second batch (`_download_closes`); any still missing is logged and keeps `None` |
| yfinance `Ticker.info` (audit) | `universe_audit.classify_ticker` | wrap-degrade — `FAIL` entry | exception → `AuditEntry(classification="FAIL", note=str(exc))`; one ticker can't abort the audit sweep |
| whit3rabbit CSV fetch (backfill) | `scripts/backfill_fear_greed_whitrabbit._fetch_csv` | fail-loud | operator-only one-shot; CSV unavailability is a configuration error (wrong SHA, network down), not a degradable state — abort + retry rather than write partial data |
| yfinance `Ticker.history` (yield curve) | `yield_curve._fetch_close` | wrap-degrade — `None` per leg | per-leg `try/except`; both legs failing → `fetch_yield_curve_snapshot` returns `None` and the cron skips today's write rather than persisting an empty row |
| yfinance statements (point-in-time backtest) | `longshort_backtest.fetch_frames` | wrap-degrade — `(None, None)` on failure | per-ticker `try/except`; a ticker with no usable statement column is simply excluded from that rank date's ranking, not the whole run (ADR-0013) |
| yfinance batch `download` (point-in-time backtest) | `longshort_backtest` via `fundamentals._batch_close_prices` | wrap-degrade — `{}` on failure | network / shape error → the run has no calendar to compute over, so `main()` logs a warning and skips the commit entirely (ADR-0013) |
| Filesystem write (snapshots) | `__main__._persist_snapshots` | fail-loud | disk full / permission denied → abort |
| Filesystem write (CNN cache) | `sentiment._write_year` | fail-loud | same rationale |
| Filesystem read (universe preset) | `universe.resolve_universe` (preset mode) | wrap-degrade — empty preset returns `[]` | orchestrator-driven case: a derived preset (e.g. `aggregated-scores-best`) can start as a 0-byte placeholder, and a run can yield zero eligible tickers legitimately. Missing-file path still fail-loud — config error |
| Filesystem read (inline `tickers` / `tickers_file`) | `universe.resolve_universe` | fail-loud — empty raises `UniverseError` | operator-typed input; an empty result is almost certainly a typo / wrong path, not a designed state |
| Filesystem read (EDGAR cache) | `sec.cik_map._fetch_json` (cached read) | fail-loud | corrupt JSON shouldn't happen on a CDN-served read; if it does, user removes `results/edgar/` to recover |
| Pydantic `model_validate` | every call | fail-loud | upstream schema break or programmer error — never wrap |

## Modules

```text
src/
├── __main__.py                       entrypoint: resolve universe -> per-ticker fetch -> rich table + results/fundamentals/<UTC>.json; `--refresh-universe NAME` branches to an orchestrator
├── __version__.py                    package version constant
├── config.py                         AppSettings(BaseSettings) — every URL/path/timeout/HTTP-shape constant; env-overridable via SSK_*
├── domain/
│   ├── universe.py                   resolve_universe(args) -> list[ticker]; presets in src/analyze_stock_kpi/assets/universes/*.txt
│   └── composite_scores.py           quality/dividend/growth/big_call/aaqs/hgi/screener 0-100 proxies; `compute_scores(snap) -> CompositeScores`
├── data_sources/
│   ├── fundamentals.py               fetch_fundamentals / fetch_price_history / fetch_universe_fundamentals — yfinance
│   ├── sentiment.py                  fetch_fear_greed() -> FearGreedSnapshot; `python -m analyze_stock_kpi.data_sources.sentiment` merges into per-year files results/series/cnn_fg/YYYY.json
│   ├── sentiment_backfill.py         parse_csv / merge_into_years — whit3rabbit/fear-greed-data CSV → per-year F&G files; one-shot gap-fill backfill (#164)
│   ├── yield_curve.py                fetch_yield_curve_snapshot / fetch_yield_curve_history — yfinance ^TNX/^FVX 5s10s slope → per-year results/series/yield_curve/YYYY.json (daily cron #165; one-shot deep backfill to 2011 via scripts/backfill_yield_curve.py, #287)
│   ├── options_oi.py                 collect_options_oi() -> (rows, raw chains) — yfinance SPY option chains → max pain / call wall / put floor / P-C OI ratio for the nearest + monthly expiry → per-year results/series/options_oi/YYYY.json; raw chains → private cache only (plan 011)
│   ├── usaspending.py                fetch_top_contractors(...) -> list[RecipientRecord] — usaspending.gov POST client
│   └── sec/
│       ├── cik_map.py                resolve_cik / lookup_record — EDGAR company_tickers_exchange.json with HTTP conditional GET + disk cache
│       ├── submissions.py            fetch_last_filed / enrich_snapshot_sec — EDGAR submissions API
│       └── xbrl.py                   fetch_xbrl_concept / enrich_snapshot_xbrl — EDGAR XBRL companyconcept cross-validation of yfinance revenue/net-income/EPS
├── orchestrators/
│   ├── aggregated_scores_best_and_worst.py  build_universe(snapshots_by_universe, snapshot_dates_by_universe, *, top_n=25, ...) -> tuple[list[str], list[str], list[AuditRow]]; cross-universe qte77 Score (`screener_score`) ranking, returns (best, worst, audit) — paired presets `aggregated-scores-best` + `aggregated-scores-worst` (#184; NOT a hedging primitive, see ADR-0005 amendment)
│   ├── federal_contractors.py        build_universe(*, fy=None, top_n=100) -> tuple[list[str], list[AuditRow]]; chains usaspending → EDGAR → yfinance
│   ├── longshort_backtest.py         pit_fundamentals/score_at/rank_dates/rebalance_dates/select/simulate/metrics/null_percentile/fidelity + fetch_frames/main — point-in-time backfilled best/worst 25 + backtested equal-weight long/short 25/25 across five cadences, two never-spliced series: B (reconstructed, D1-D14) + A (genuine decisions via `aggregated_scores_best_and_worst.build_universe`, D15-D19), both append-only/frozen (ADR-0013)
│   └── universe_audit.py             classify_ticker / audit_universes -> UniverseAuditReport; operator triage for stale-US-ticker rot (#168)
├── assets/
│   └── universes/                    preset *.txt ticker lists (one per universe name)
└── utils/
    ├── http_ua.py                    USER_AGENTS pool (re-exported from settings), STABLE_USER_AGENT, pick_user_agent(), require_https()
    └── parse_args.py                 CliArgs(BaseSettings) — pydantic-settings CLI + env (env_prefix="SSK_")
```

## Data flow (v1.1.0 current)

```text
CLI args  ──► CliArgs(BaseSettings)
                  │
                  ▼
            sentiment.fetch_fear_greed()  ──► rich banner (best-effort; failure logs and continues)
                  │
                  ▼
            universe.resolve_universe()
                  │  list[ticker]
                  ▼
        fundamentals.fetch_universe_fundamentals()
                  │  list[FundamentalsSnapshot]   (sequential, tqdm, per-ticker errors logged + skipped)
                  ▼
   rich table (equities + ETFs only)  +  json.dumps -> results/fundamentals/<UTC>.json
```

A separate daily GitHub Actions cron (`.github/workflows/fear-greed.yaml`) runs `python -m analyze_stock_kpi.data_sources.sentiment`, which loads each affected per-year history file (`results/series/cnn_fg/YYYY.json` — a date-sorted JSON array), upserts the live headline (force, since CNN updates intraday) plus any historical points CNN now exposes that are missing or stale on disk, and rewrites only the year files that changed. The workflow checks out the `data` branch (not `main`) so accumulated history is present before `sentiment.py` merges, then commits the changed year files via the REST Git Data API (Blob → Tree → Commit → Ref) invoked from `actions/github-script@v9`. Commits created via this API path with the workflow's `GITHUB_TOKEN` are signed by GitHub's web-flow PGP key and marked `verified: true` — required by the repo's `required_signatures` ruleset on `main`. The `data` branch lives outside the ruleset's `~DEFAULT_BRANCH` scope, so direct pushes to it succeed.

A second cron (`.github/workflows/demo-snapshot.yaml`, Sunday 06:15 UTC) runs `make run UNIVERSE=qte77-watchlist`, renames the timestamped output to `results/demo/qte77-watchlist/YYYY-MM-DD.json`, rebuilds the manifest via `scripts/build_demo_manifest.py`, and commits both files to the `data` branch through the same verified-commit mechanism. It fans out this way across every **non-derived** universe in `ui/public/universes.json` (`"derived"` field absent or `false`) — the seven base universes plus `federal-contractors`.

`.github/workflows/universe-builder.yaml` runs as the last job of `demo-snapshot.yaml` (a `workflow_call` that `needs:` every snapshot leg, so it runs only when they all succeed). Its `aggregated-scores-{best,worst}` legs (`"derived": true` in `ui/public/universes.json`) pull the seven base universes' just-written `results/demo/<u>/` snapshots, run `aggregated_scores_best_and_worst.build_universe` to rank them, then write BOTH the preset `.txt` (next week's membership) AND `results/demo/<preset>/<date>.json` + `index.json` directly from the exact `FundamentalsSnapshot` objects that were ranked/classified (`ranked_snapshots`, `scripts/build_aggregated_scores_best_and_worst._write_demo_snapshot`) — never a second, independent yfinance fetch. `demo-snapshot.yaml` explicitly excludes these derived ids from its own fan-out and `workflow_dispatch` choices, so a ticker always shows the identical qte77 Score in the aggregated/derived list and its source universe's own snapshot for the same date (previously: `demo-snapshot.yaml` re-fetched the derived universes itself via `make run`, recomputing a fresh, independently-timed `screener_score` that could disagree with the ranking/classification audit — e.g. a worst-list ticker outscoring a best-list one). The `enhanced-kpi-screener-{longs,shorts}` legs were retired on 2026-09-29 (#413, ADR-0014 amendment).

A third workflow (`.github/workflows/gh-pages.yaml`) builds `ui/` with Vite (`npm run build` → `ui/dist`) and deploys it to GitHub Pages via `actions/upload-pages-artifact` + `actions/deploy-pages` whenever `ui/**` changes. The dashboard fetches data files at runtime cross-origin from `raw.githubusercontent.com/qte77/analyze-stock-kpi/data/results/…`; this decouples data-update cadence from page deploys.

A fourth cron (`.github/workflows/portfolio.yaml`, Saturdays 12:00 UTC — no other data-branch writer runs then) runs `python -m analyze_stock_kpi.orchestrators.longshort_backtest`, which recomputes **two never-spliced series** (ADR-0013 amendment 2026-09-24, D15/D17): **series B** re-ranks every D1 base universe by the point-in-time-only `score_at` at each weekly rank date (a statement becomes usable 90 days after its period end for a US issuer and 120 days for a non-US one: by exchange suffix, a short known-issuer list, an OTC-ADR shape, or since #419 the issuer's `country`, which can only lengthen the lag; D18), and **series A** re-ranks the genuine `data`-branch snapshot dates with the full live qte77 Score via `aggregated_scores_best_and_worst.build_universe`. Both are **append-only / frozen** — a run only appends new dates; already-written rows/lists are never recomputed, and the summary/metrics are read back from what's actually on disk. A `method_version` bump is the only explicit full-rebuild path. Series B writes `results/series/backtest/<cadence>/YYYY.json`, `results/backtest/lists/YYYY.json`, `results/backtest/trades/<cadence>/YYYY.json` and `results/backtest/summary.json`; series A writes the parallel `results/series/backtest_genuine/<cadence>/YYYY.json`, `results/backtest_genuine/lists/YYYY.json`, `results/backtest_genuine/trades/<cadence>/YYYY.json` and `results/backtest_genuine/summary.json` — all on the `data` branch through the same verified-commit mechanism. Raw prices and statement line items never reach `data` — `fetch_frames` and `write_closes_cache` cache them only under the gitignored `results/prices/` (never checked out from `data`, never matched by the commit filter). Since #418 the workflow restores `results/prices/` from a private cache repo before the run and pushes new files back after it (only when both the `CACHE_REPO_TOKEN` secret, a fine-grained PAT scoped to that repo, and the `CACHE_REPO` secret, the owner/name of the private cache repo, exist), so statement history outlives yfinance's ~4–5 fiscal-year window. `results/backtest/lists/YYYY.json` (series B, incl. its most recent entry) stays a **purely historical, `score_bt`-ranked backfill** — the dashboard's backtest section does not display it as "today's" candidates (ADR-0014): `ui/app.js`'s `loadCurrentAggregatedCandidates` sources that panel from the `aggregated-scores-best`/`-worst` demo snapshots instead. Series A (D16) is a separate, later addition ranked with the full live `screener_score` directly (not `score_at`), so it is unaffected by ADR-0014's score-drift defect by construction — it reuses `build_universe` itself rather than a second display copy of its output.

A fifth cron (`.github/workflows/options-oi.yaml`, weekdays 13:07 UTC; OI checked to be stable intraday, 2026-11-23) runs `python -m analyze_stock_kpi.data_sources.options_oi`: it derives max pain, call wall, put floor, put/call OI ratio, total OI and the null-OI share for SPY's nearest and monthly expiry and merges them into `results/series/options_oi/YYYY.json` on `data` (same verified-commit mechanism). Collection only — no Score or dashboard use until the backtest supports it ([ADR-0015](decisions/0015-options-oi-levels-collection.md)). The raw option chains go only to the gitignored `results/prices/options/SPY/<date>.json` and, with `CACHE_REPO_TOKEN` and `CACHE_REPO`, the private cache repo.

v1.1.0 attaches a `CompositeScores` object to every `FundamentalsSnapshot` after fetch via `model_copy(update={"composite_scores": compute_scores(snap)})`. The rich summary table appends Quality / Div / Growth columns only when `--show-scores` is passed; persistence carries the composites unconditionally.

## Public types (`pydantic.BaseModel`)

| Type | Module | Role |
|---|---|---|
| `CliArgs(BaseSettings)` | `utils/parse_args.py` | CLI + env input — `cli_parse_args=True`, `extra="forbid"` |
| `FundamentalsSnapshot` | `fundamentals.py` | Per-ticker fundamentals — ~35 aliased fields including the post-fetch enrichments `roi`, `rd_to_revenue`, `fcf_margin` (#192 Phase 2b; `Ticker.cashflow` + `Ticker.income_stmt`, EQUITY-gated), `sortino_ratio` plus its informational `sortino_3y/5y/10y/20y/30y` windows and an optional CLI-only `sortino_custom` frame (see [ADR-0004](decisions/0004-price-history-composite-input.md) and plan [007](https://github.com/qte77/analyze-stock-kpi/blob/815d93b8df3b4f7f5965a50ab24dac5f4d573593/docs/plans/007-longshort-portfolio-and-multiwindow-sortino.md)) the headquarters `country` (from `info`; read by the backtest's filing-lag rule, #419), and the analyst-rating bucket `analyst_recommendation` (#192 Phase 2a; alias `recommendationKey`, already in the yfinance `info` payload — no extra HTTP); sparse for non-equities |
| `FearGreedSnapshot` | `sentiment.py` | CNN F&G headline (score, rating, timestamp, prev close/1w/1m/1y) + optional `subindicators` map of 9 named `SubindicatorReading` entries (score, rating, raw_value); see [`cnn-fg-api.md`](cnn-fg-api.md) for what's backfillable vs daily-only |
| `CompositeScores` | `composite_scores.py` | Quality/dividend/growth/big_call/aaqs/hgi/screener 0-100 proxies derived from `FundamentalsSnapshot`; simplified formulas per [`decisions/0002-simplified-composites.md`](decisions/0002-simplified-composites.md) amended by [`decisions/0004-price-history-composite-input.md`](decisions/0004-price-history-composite-input.md) |
| `BacktestDailyRow` / `BacktestListEntry` / `BacktestSummary` | `orchestrators/longshort_backtest.py` | Frozen data contract shared by series B (reconstructed backfill) and series A (genuine decisions) ([ADR-0013](decisions/0013-point-in-time-backtest.md), amendment 2026-09-24) — daily-marked gross/net long/short returns per cadence, the best/worst-25 per rank date, and the summary metrics/null-benchmark/fidelity block (`null`/`fidelity` may be `None` for series A); raw prices and statement line items are never persisted |

## External boundaries

- **`yfinance`** — fundamentals (`Ticker.info`) + price history (`Ticker.history`); rate-limit risk; live tests tagged `@pytest.mark.network` (excluded from default `make test`, opt in via `pytest -m network`). `_normalize_yfinance_info` in `src/analyze_stock_kpi/data_sources/fundamentals.py` divides the current percentage-shaped `info["dividendYield"]` by 100 at the fetch boundary so the rest of the codebase sees fractional yields. `fetch_universe_fundamentals` adds a batched `yf.download(tickers, period="max")` once per run, sliced per-ticker into Sortino at 1y (the composite input; unchanged), 3y, 5y, 10y, 20y and 30y windows, plus an optional operator-chosen custom `[--sortino-from, --sortino-to]` frame — see [ADR-0004](decisions/0004-price-history-composite-input.md). `_fetch_rd_to_revenue` reads `Ticker.income_stmt` per EQUITY ticker for the R&D / Revenue ratio. `_fetch_fcf_margin` reads `Ticker.cashflow` + `Ticker.income_stmt` per EQUITY ticker for the Free-Cash-Flow margin (criterion 12 of #192).
- **SEC EDGAR JSON endpoints** — `www.sec.gov/files/company_tickers_exchange.json` (CIK / ticker registry) and `data.sec.gov/submissions/CIK<10>.json` (per-company filing index); SEC prefers *identity-shape* `User-Agent`. `_fetch_json` / `fetch_last_filed` send `settings.sec_user_agent` — identity-shape default (RFC 2606 placeholder, opposite of CNN below); operator overrides via `SSK_SEC_USER_AGENT` env (CI: `vars.SEC_USER_AGENT`). Stdlib `urllib.request`, no extra deps. Disk cache at `settings.edgar_cache_dir` lets `_http_error_cache_fallback` survive 403/304 once primed; first cold-cache CI call can still 403 if the placeholder default is rejected. Rationale in [ADR-0006 amendment 2026-05-22 (later)](decisions/0006-federal-contractors-universe.md).
`sec.xbrl.fetch_xbrl_concept` additionally calls `data.sec.gov/api/xbrl/companyconcept/CIK<10>/us-gaap/<concept>.json` (same headers, same stdlib `urllib.request` client, no disk cache) to cross-validate yfinance revenue / net-income / EPS against SEC XBRL facts.
- **CNN F&G JSON endpoint** — `production.dataviz.cnn.io/index/fearandgreed/graphdata`; requires browser-shape headers (UA + `Accept` + `Referer`; returns 418 otherwise); stdlib `urllib.request`, no extra deps. Observed schema in [`cnn-fg-api.md`](cnn-fg-api.md). Classified as Tier 0 (keyless, default-on, public-`data`-branch-persistable) per [ADR-0005](decisions/0005-sentiment-risk-sources.md)'s three-tier framework — additional sentiment / risk sources must declare their tier under the same rubric.
- **GitHub Actions cron** — `.github/workflows/fear-greed.yaml` (daily 21:30 UTC) commits per-year history files `results/series/cnn_fg/YYYY.json`; `.github/workflows/demo-snapshot.yaml` (Sunday 06:15 UTC) commits per-week universe snapshots under `results/demo/<UNIVERSE>/`. Both target the `data` branch via verified REST Git Data API commits from `actions/github-script@v9`.
- **`financetoolkit`** — *not used; v1.1.0 composites use simplified formulas with point-in-time `FundamentalsSnapshot` inputs only. See [`decisions/0001-defer-financetoolkit.md`](decisions/0001-defer-financetoolkit.md) and [`decisions/0002-simplified-composites.md`](decisions/0002-simplified-composites.md).*

## What's not here

- Traderfox provider, Playwright, DOM scraping (removed; see [`decisions/0000-remove-traderfox.md`](decisions/0000-remove-traderfox.md))
- Long/short hedging strategy (Mansfield RS, regime split, ranking) — deferred per [ADR-0003](decisions/0003-defer-rs-hedging-epic.md)
- Paid-data integrations (CDS, Bloomberg, FMP) — explicitly out of scope per [`UserStory.md`](UserStory.md)

## Distribution scope

The repo tree splits into three concentric scopes per
[ADR-0007](decisions/0007-package-vs-infrastructure-boundary.md):
**package** (`src/` + `README.md`, ships in the wheel),
**repo infrastructure** (`scripts/`, `.github/`, `Makefile`, lint
configs — CI-only), and **demo + dev docs** (`ui/`,
`docs/*.md`, `tests/` — reference / showcase only). One-way
direction rule: infrastructure and demo MAY import from package;
package MUST NOT reference scripts or workflow artifacts, and the
`data` branch is consumed only by the demo dashboard.

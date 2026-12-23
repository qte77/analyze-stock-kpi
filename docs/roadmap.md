# Roadmap

Issues link to [GitHub Issues](https://github.com/qte77/analyze-stock-kpi/issues). See [`UserStory.md`](UserStory.md) for product intent and [`architecture.md`](architecture.md) for module structure.

## 0.3.0 — Tooling foundation [x]

Adopt qte77 ecosystem conventions (uv, ruff, pyright, Makefile, AGENTS.md, validate.yaml CI), Apache-2.0 license, working `make run`, runtime fixes.

**Shipped:** PR #2 (uv+ruff+pyright stack), #11 (plugins), #12 (orphan cleanup), #13 (pyright gate), #14 (Apache-2.0 + badges + `make run`), #15 (runtime fixes).

## 0.4.0 — Library-based KPI architecture [x]

Replace the Traderfox Playwright scraper with library-based fundamentals, asset-universe abstraction, and CNN F&G sentiment.

**Shipped:**

- [x] Governance scaffold + complexity gates wired into CI — PR #24
- [x] Decommission Traderfox scraper — issue [#19](https://github.com/qte77/analyze-stock-kpi/issues/19), PR #25
- [x] Universe layer (stocks/ETFs/FX/commodities/crypto/indices via Yahoo symbology) — issue [#20](https://github.com/qte77/analyze-stock-kpi/issues/20), PR #26
- [x] Mandatory markdownlint + lychee link checking (qte77 convention) — PRs #27 + #28
- [x] Fundamentals via yfinance — `FundamentalsSnapshot` with identity / valuation / profitability / financial health / growth / dividends / per-share / 52-week range fields. `financetoolkit` deferred per [ADR-0001](decisions/0001-defer-financetoolkit.md) — issue [#16](https://github.com/qte77/analyze-stock-kpi/issues/16), PR #28
- [x] CNN Fear & Greed sentiment + scheduled workflow — issue [#17](https://github.com/qte77/analyze-stock-kpi/issues/17), PRs #30-#37
- [x] README rewrite reflecting new architecture — issue [#3](https://github.com/qte77/analyze-stock-kpi/issues/3), PR #40

## 0.5.0 — Composite proxy scores [x]

Reproduce Traderfox-style aggregate signals as transparent, formula-documented composites built on v0.4.0's fundamentals. Simplified formulas use only point-in-time `FundamentalsSnapshot` inputs plus `info["beta"]`; multi-year trend formulas (Piotroski, CAGR, FCF coverage) are deliberately deferred per [ADR-0002](decisions/0002-simplified-composites.md).

**Shipped:**

- [x] `CompositeScores(BaseModel)` with quality / dividend / growth / big_call / aaqs / hgi proxies; each formula documented in docstrings — issue [#18](https://github.com/qte77/analyze-stock-kpi/issues/18), PR #42

## 0.5.1 — Data-quality follow-ups [x]

Patch release covering issues surfaced by the v0.5.0 composites work.

**Shipped:**

- [x] Normalize `dividend_yield` at the fetch boundary so the table render, JSON output, and composite formulas all see one convention — issue [#43](https://github.com/qte77/analyze-stock-kpi/issues/43), PR #51

## 0.6.0 — Demo dashboard on GitHub Pages [x]

The original v0.6.0 RS hedging scope was deferred per [ADR-0003](decisions/0003-defer-rs-hedging-epic.md); the milestone was repurposed for a read-only static dashboard that visualizes the repo's two existing committed datasets (CNN F&G + weekly fundamentals snapshots).

**Goals:**

- [x] Weekly fundamentals snapshot workflow (`demo-snapshot.yml`) committing to `results/demo/qte77-watchlist/YYYY-MM-DD.json` on a separate `data` branch via verified REST Git Data API commits — PR #60 + follow-up #61
- [x] Rewrite `fear-greed.yaml` to the same verified-commit pattern, fixing the cron broken by the `required_signatures` ruleset — PR #60 + #61
- [x] GitHub Pages deploy (`gh-pages.yaml`) using modern `actions/upload-pages-artifact` + `actions/deploy-pages` of `docs/demo/*` — issue [#59](https://github.com/qte77/analyze-stock-kpi/issues/59)
- [x] Static dashboard (`docs/demo/{index.html,app.js,style.css}`) — F&G 2-year chart + universe table with date selector, fetching cross-origin from `raw.githubusercontent.com/.../data/results/...`
- [x] **Dashboard KPI expansion** — 13-column main table (P/E (fwd) / PEG / Beta / R&D/Rev % / Op M % / ROE / ROA / Current / Sortino / Score), English tooltips, mobile-graceful CSS, off-by-one fix in composite-scores detail panel. New snapshot fields (`trailing_peg_ratio`, `roi`, `rd_to_revenue`, `sortino_ratio`) and 7th composite (`screener_score`) per [ADR-0004](decisions/0004-price-history-composite-input.md).

## 1.0.0 — Release engineering + headline weighting [x]

**Shipped:**

- [x] Factor-weighted `screener_score` replaces the unweighted composite aggregate — issue [#84](https://github.com/qte77/analyze-stock-kpi/issues/84)
- [x] `tag-release` workflow, README screenshot, copyright + docstring polish — issue [#90](https://github.com/qte77/analyze-stock-kpi/issues/90)
- [x] Auto-generated `llms.txt` via `qte77/gha-llms-txt-action` — issue [#80](https://github.com/qte77/analyze-stock-kpi/issues/80)
- [x] Dashboard polish — detail-panel dismiss (#89), sticky-header fix, lint-gate tightening

## Post-1.0 polish [in progress on `main`]

Shipped on `main`; rolls into the next semver tag. See the `[Unreleased]` block in [`CHANGELOG.md`](../CHANGELOG.md) + the `changelog.d/` fragments for the canonical inventory.

**Shipped:**

- [x] **Universe coverage audit** — `scripts/audit_universes.py` + `src/analyze_stock_kpi/orchestrators/universe_audit.py` classify every bundled-preset ticker against current Yahoo data (OK / SPARSE / FAIL) — issue [#168](https://github.com/qte77/analyze-stock-kpi/issues/168), PR #174
- [x] **F&G historical backfill** — `scripts/backfill_fear_greed_whitrabbit.py` + `src/analyze_stock_kpi/data_sources/sentiment_backfill.py` extend the dashboard's long-term context from ~13 months to ~14 years via the [`whit3rabbit/fear-greed-data`](https://github.com/whit3rabbit/fear-greed-data) mirror; ADR-0005 amendment classifies as Tier-0 — issue [#164](https://github.com/qte77/analyze-stock-kpi/issues/164), PR #178
- [x] **Per-cell empty-reason tooltips** — `docs/demo/lib/empty_reason.js` explains structural gaps (bank R&D, bank current-ratio, CAD-bank ROE/ROA) so "—" cells answer "why" — issue [#170](https://github.com/qte77/analyze-stock-kpi/issues/170), PR #173
- [x] **Long-term context tab** + monthly F&G aggregation (median + average), click-to-filter sector donut, theme toggle, multi-universe overlay — issue [#159](https://github.com/qte77/analyze-stock-kpi/issues/159) and follow-ups
- [x] **5s10s yield curve slope panel** — `src/analyze_stock_kpi/data_sources/yield_curve.py` + `.github/workflows/yield-curve.yaml` (daily cron, 22:30 UTC, Tier-0 yfinance `^TNX` / `^FVX`) + new "5s10s slope" tab in the long-term-context panel. Issue [#165](https://github.com/qte77/analyze-stock-kpi/issues/165).
- [x] **Changelog tooling** — `scriv` fragments replace direct `[Unreleased]` edits; eliminates the parallel-PR conflict pattern — PR #175
- [x] **Doc architecture split** — `CONTRIBUTING.md` carries shared dev workflow (humans + AI); `AGENTS.md` shrinks to AI-agent-specific behavioural rules — PR #177
- [x] **DRY refactor: shared per-year loader** — `loadFearGreedYears` + `loadYieldCurveYears` collapsed into `loadYearsFromBranch(pathPrefix, sortKey)` in `docs/demo/app.js`; future Tier-0 per-year sources plug in as one-line wrappers — issue [#181](https://github.com/qte77/analyze-stock-kpi/issues/181), PR #189
- [x] **lychee install fix** — Makefile `setup_lychee` recipe extracts the binary from the lycheeverse wrapper-dir tarball; drops `sudo` per qte77 convention; factors install path into `LYCHEE_BIN` — issue [#149](https://github.com/qte77/analyze-stock-kpi/issues/149), PR #188 (co-authored by @onurege3467)
- [x] **Universe pruning: drop crypto-top10** — preset removed from `src/analyze_stock_kpi/assets/universes/`, `FALLBACK_UNIVERSE_IDS`, `universes.json`, demo-snapshot matrix; freed the cross-universe aggregator's source set from a non-equity preset that would have been ineligible anyway — issue [#190](https://github.com/qte77/analyze-stock-kpi/issues/190), PR #191
- [x] **Aggregated-scores best + worst universe pair (Phase 1 of long/short screener)** — new `src/analyze_stock_kpi/orchestrators/aggregated_scores_best_and_worst.py` + weekly cron + PR-on-diff workflow; cross-universe meta preset emitted as **two paired universes** (`aggregated-scores-best` + `aggregated-scores-worst`, 25 tickers each, ranked by composite-mean); explicit "NOT a hedging primitive" framing in ADR-0005 amendment. Establishes the paired-output pattern Phase 2 #192 will reuse for gated longs/shorts — issue [#184](https://github.com/qte77/analyze-stock-kpi/issues/184)
- [x] **Universe-builder workflow consolidation** — `federal-contractors-refresh.yaml` + `aggregated-scores-best-and-worst-refresh.yaml` collapse into one matrix-driven `universe-builder.yaml`; adding a future universe (e.g. Phase 2 #192) becomes a ~7-line config addition instead of a 130-line copy-paste. Fixes two duplication-bugs from the parallel-workflows era: invalid JS escape (#194) and preset-PR bundling 100k lines of index state (#195).
- [x] **Enhanced KPI long/short screener — Phase 2a** — `src/analyze_stock_kpi/orchestrators/enhanced_kpi_screener_longshort.py` ships 13 of the issue's 16 conjunctive-gate criteria (every gate that reads an existing `FundamentalsSnapshot` field plus criterion 14 via the new `analyst_recommendation` model field — no new HTTP). Paired output (`enhanced-kpi-screener-longs.txt` + `…-shorts.txt`); long ∩ short empty by construction. Wired into `universe-builder.yaml`, `demo-snapshot.yaml`, and `docs/demo/universes.json`. Deferred to Phase 2b: criterion 12 (FCF margin, needs `Ticker.cashflow`) and criterion 15 (tech rating, blocked on #21). PR #228, partial closure of issue [#192](https://github.com/qte77/analyze-stock-kpi/issues/192). *Retired 2026-09-29 (#413): the gates selected almost nothing (shorts empty on every snapshot date, longs 0–3); see ADR-0014's amendment.*
- [x] **Dashboard polish batch** — dark-mode chart grid + axis label contrast fix (#205 → PR #220), screener_score label renamed to "qte77 Score" across detail panel / radar / time-series (#203 → PR #221), strict 12-month TTM trim on the F&G rolling chart (#207 → PR #222), `1y | 5y | 10y | all` time-window chips on the long-term F&G + 5s10s charts (#206 → PR #227), Op M % hidden in simple view (PR #229), score-cell tooltip surfaces `mean_composite` on aggregator universes (closes #218 → PR #231).
- [x] **CI hygiene** — dependabot grouping per ecosystem (PR #219), `sam.gov` added to lychee's exclude list to silence pre-existing 403-to-bots flake repo-wide (PR #223), `demo-snapshot.yaml` matrix fan-out now reads `docs/demo/universes.json` as the source of truth instead of a hardcoded JSON literal (PR #232), `"no history yet"` empty-hint string deduped into one constant (PR #224).
- [x] **SEC XBRL cross-validation** — `src/analyze_stock_kpi/data_sources/sec/xbrl.py` fetches SEC XBRL `companyconcept` revenue / net-income / EPS and cross-validates against yfinance, attaching `sec_revenue_delta_pct` / `sec_net_income_delta_pct` / `sec_eps_delta_pct` to every `FundamentalsSnapshot`; `total_revenue` / `net_income_to_common` promoted to permanent snapshot fields. Issue [#101](https://github.com/qte77/analyze-stock-kpi/issues/101), PR [#373](https://github.com/qte77/analyze-stock-kpi/pull/373). Plan [`xbrl-crossval`](https://github.com/qte77/analyze-stock-kpi/blob/815d93b8df3b4f7f5965a50ab24dac5f4d573593/docs/plans/004-xbrl-crossval.md).
- [x] **Multi-window Sortino** — per-ticker `sortino_ratio` (1y, unchanged composite input) plus informational `sortino_3y/5y/10y/20y/30y` windows (`None` when price history doesn't reach back far enough), shown as detail-panel rows, plus a CLI-only custom frame via `--sortino-from`/`--sortino-to` → `sortino_custom`. PR [#394](https://github.com/qte77/analyze-stock-kpi/pull/394). Plan [`007`](https://github.com/qte77/analyze-stock-kpi/blob/815d93b8df3b4f7f5965a50ab24dac5f4d573593/docs/plans/007-longshort-portfolio-and-multiwindow-sortino.md) (PR A).
- [x] **Hypothetical long/short model portfolio** *(superseded by the point-in-time backtest, plan 008 — see below)* — forward-only, dollar-neutral: long `aggregated-scores-best`, short `aggregated-scores-worst`, weighted by a joint Min Variance optimizer (`domain/portfolio_optimizer.py`, optional `portfolio` extra), weekly + monthly rebalance cadences, weekly cron (`.github/workflows/portfolio.yaml`), new dashboard `#portfolio-section`. No stored NAV — weekly returns compounded client-side; no transaction-cost model. [ADR-0012](decisions/0012-longshort-model-portfolio.md), PR [#395](https://github.com/qte77/analyze-stock-kpi/pull/395). Plan [`007`](https://github.com/qte77/analyze-stock-kpi/blob/815d93b8df3b4f7f5965a50ab24dac5f4d573593/docs/plans/007-longshort-portfolio-and-multiwindow-sortino.md) (PR B).
- [x] **One qte77 Score everywhere** — `aggregated-scores-best`/`-worst` now rank by `screener_score` ("qte77 Score") instead of the mean of the 7 composites, so a ticker's Score column and rank always agree with its screener_score on every universe; the dashboard's `effectiveScore()`/`meanComposite()` aggregator special case is removed. Also confirms (root-caused via a deterministic interior-NaN-gap test) that #394's `close.dropna()` fix already makes `sortino_ratio` — and therefore `screener_score` — identical for the same ticker regardless of which universe batch it was fetched in.
- [x] **Point-in-time backfilled best/worst 25 + backtested long/short 25/25 — engine, cron + removals** — `orchestrators/longshort_backtest.py` ranks every base universe by a point-in-time-only reduction of the qte77 Score (`score_at`, reusing `screener_score` unchanged) at each weekly rank date since 2023-03-31, and simulates five equal-weight 25/25 cadences (monthly primary, quarterly-after-filings, monthly-with-buffer, weekly, buy-and-hold) with a 10 bp turnover cost, a seeded null benchmark and a live-score fidelity check. Replaces ADR-0012's Min-Variance forward tracker; `domain/portfolio_optimizer.py`, `orchestrators/longshort_portfolio.py` and the `portfolio`/`scipy` extra are removed. New weekly cron (`.github/workflows/portfolio.yaml`, Saturdays 12:00 UTC, full deterministic recompute). [ADR-0013](decisions/0013-point-in-time-backtest.md), PR [#404](https://github.com/qte77/analyze-stock-kpi/pull/404). Plan [`008`](https://github.com/qte77/analyze-stock-kpi/blob/815d93b8df3b4f7f5965a50ab24dac5f4d573593/docs/plans/008-pit-longshort-backtest.md) (PR C); the dashboard section shipped separately in PR [#403](https://github.com/qte77/analyze-stock-kpi/pull/403).
- [x] **Backtest: genuine-decision series, freeze, rebalance log + foresight audit** — the headline series A ranks the live qte77 Score on the actual snapshot dates (since 2026-05-31), with the reconstructed backfill kept as a separate series B. Both are frozen append-only, add a `yearly` cadence and a per-cadence rebalance log (when, why, which long/short names changed), and use a 90/120-day US/non-US filing lag. An independent falsify-then-verify audit found no look-ahead, but it did find data defects (NaN scored as 100, negative adjusted closes, rank-date-close fills, a benchmark off-by-one, the series starting in 1962), all fixed before the history was frozen. The dashboard shows A as the headline and B collapsible, and clearing a filter now also clears it from the URL. PRs [#409](https://github.com/qte77/analyze-stock-kpi/pull/409), [#410](https://github.com/qte77/analyze-stock-kpi/pull/410), [#414](https://github.com/qte77/analyze-stock-kpi/pull/414); plan [008](https://github.com/qte77/analyze-stock-kpi/blob/815d93b8df3b4f7f5965a50ab24dac5f4d573593/docs/plans/008-pit-longshort-backtest.md).

- [x] **Dashboard redesign: the ranking first, the rest one click away** — Latest picks lead; market mood, "How it's tested" and "Browse all stocks" (with a quick search) are collapsed; row detail works in Simple view with KPIs grouped by the Score's four factors (#426); a Methodology section holds the reference text; the tabs work with the arrow keys. Plan [`010-ui-redesign-progressive-disclosure.md`](https://github.com/qte77/analyze-stock-kpi/blob/815d93b8df3b4f7f5965a50ab24dac5f4d573593/docs/plans/010-ui-redesign-progressive-disclosure.md); v1.5.0 (slices 0–3) and v1.6.0 (slices 4–7), 2026-09-29/30.
- [x] **No S&P 500 / VIX index levels on `data`** — the CNN F&G sub-indicators keep score + rating, but their index-level `raw_value`s are dropped at parse time and scrubbed from the year files. [ADR-0011 amendment](decisions/0011-equity-macro-overlay-via-spy-indexed-returns.md), PR [#556](https://github.com/qte77/analyze-stock-kpi/pull/556), 2026-11-22.
- [x] **Private price/statement cache for the backtest** — `portfolio.yaml` restores and saves `results/prices/` via a private cache repo (`CACHE_REPO`: owner/name of the private cache repo; `CACHE_REPO_TOKEN`: its access token), so statement history stops aging out of yfinance's window. Issue [#418](https://github.com/qte77/analyze-stock-kpi/issues/418), PR [#560](https://github.com/qte77/analyze-stock-kpi/pull/560); restore/save verified 2026-11-22, growth check pending (plan [009](plans/009-backtest-carry-over.md)).
- [x] **Daily SPY options open-interest levels (collection only)** — `data_sources/options_oi.py` + `.github/workflows/options-oi.yaml` (weekdays) write max pain, call wall, put floor and the put/call OI ratio for the nearest + monthly expiry to `results/series/options_oi/`; raw chains stay in the private cache. [ADR-0015](decisions/0015-options-oi-levels-collection.md), issue [#563](https://github.com/qte77/analyze-stock-kpi/issues/563), PRs #564–#566; plan [011](plans/011-options-oi-levels.md).

**Open / queued (research + medium-effort):**

- [x] **Enhanced KPI long/short screener — Phase 2b (FCF margin)** — criterion 12 (`fcf_margin` enrichment via `Ticker.cashflow` / `Ticker.income_stmt`, EQUITY-gated, `_find_row` reuse) wired into `_NUMERIC_GATES`; screener now runs 15 of 16 criteria. ADR-0002 amended. Offline + `@pytest.mark.network` live tests added. PR [#248](https://github.com/qte77/analyze-stock-kpi/pull/248), closes [#192](https://github.com/qte77/analyze-stock-kpi/issues/192). Tech-rating (criterion 15) stays parked under "Open research" pending #21. *Retired 2026-09-29 (#413): the gates selected almost nothing (shorts empty on every snapshot date, longs 0–3); see ADR-0014's amendment.*
- [x] ~~**Gate-threshold tuning for the long/short screener** — Phase 2a's conjunction returned 0 candidates each side on a 7-universe source set; the post-#248 longs preset is now META + NVDA + AVGO (3) on the same set. Thresholds remain honest-but-strict; worth revisiting once a broader source-universe spread lands.~~ *Dropped 2026-09-29: the screener was retired (#413).*
- [x] **Surface "Why these universes?" dashboard tab** — analog of the F&G "Why these charts?" pane; explains best/worst (qte77 Score ranking) vs longshort (conjunctive-gate filter) so the empty-state for unpopulated universes reads as a design outcome, not a bug. Shipped as the `<details id="universe-help">` expander — PR [#235](https://github.com/qte77/analyze-stock-kpi/pull/235).
- [x] **Score-cell heatmap legibility** — the EyeRest score ramp is too faint to separate best / worst / mid. Issue [#286](https://github.com/qte77/analyze-stock-kpi/issues/286); shipped as a diverging 3-stop ramp in PR #292.
- [x] **Backfill F&G long-term + 5s10s history deeper** — CNN F&G + the 5s10s slope now reach **2011** on the `data` branch (new `scripts/backfill_yield_curve.py` forces a full `period=max` yfinance fetch; F&G via the whit3rabbit mirror), and the demo loader (`loadYearsFromBranch`) now fetches the full year range so the charts paint it. Issue [#287](https://github.com/qte77/analyze-stock-kpi/issues/287), PRs #297 + #300; plan [`backfill-history`](https://github.com/qte77/analyze-stock-kpi/blob/815d93b8df3b4f7f5965a50ab24dac5f4d573593/docs/plans/001-backfill-history.md).
- [x] **Merge F&G long-term + 5s10s into one chart + SP500** (log secondary axis) — collapse the two long-term-context tabs, overlay SP500 price; 5s10s normalized or a third axis. Issue [#288](https://github.com/qte77/analyze-stock-kpi/issues/288), plan [`merge-longterm-charts`](https://github.com/qte77/analyze-stock-kpi/blob/815d93b8df3b4f7f5965a50ab24dac5f4d573593/docs/plans/003-merge-longterm-charts.md); depends on #287. Shipped in PR #322 (the "Long-term context" chart).
- [x] **Consolidate JS tooling + tests into `ui/`** (Vite build, deploy `dist`) — `package.json` + eslint/prettier/vitest configs + `tests/demo/` moved under `ui/`; Vite emits `ui/dist` and gh-pages deploys it; vendored Chart.js/Fuse.js + `universes.json` live in `ui/public/`. Data stays runtime-fetched. [ADR-0010](decisions/0010-consolidate-js-tooling-into-ui-vite-build.md), issue [#289](https://github.com/qte77/analyze-stock-kpi/issues/289).
- [x] **Restructure data-branch `results/` layout (group by kind)** — regrouped into `series/` + `demo/` + `audit/<universe>/`; coordinated data move (copy → redeploy → delete) kept the live demo 404-free. PR #305 (2026-06-18). Plan [`restructure-results`](https://github.com/qte77/analyze-stock-kpi/blob/815d93b8df3b4f7f5965a50ab24dac5f4d573593/docs/plans/005-restructure-results.md); `demo/`→`snapshots/` rename
  dropped ([#368](https://github.com/qte77/analyze-stock-kpi/issues/368), closed as not planned)
  (originally folded into #289, which shipped without it).

## Deferred

- [ ] RS hedging epic — parent [#4](https://github.com/qte77/analyze-stock-kpi/issues/4); sub-issues [#8](https://github.com/qte77/analyze-stock-kpi/issues/8) (Mansfield RS), [#9](https://github.com/qte77/analyze-stock-kpi/issues/9) (regime-split returns), [#10](https://github.com/qte77/analyze-stock-kpi/issues/10) (long/short ranking + CLI). Deferred per [ADR-0003](decisions/0003-defer-rs-hedging-epic.md); behavioral price analytics fits a sibling repo (e.g. `qte77/regime-hedging`) consuming `results/fundamentals/<UTC>.json`.
- [ ] Seasonality analysis — deferred by the owner 2026-11-22 (no issue); revisit only on request.

## Open research (no milestone)

- [ ] Options OI levels as a price signal — test distance to max pain / walls vs return to expiry with the point-in-time backtest once ≥ 6 months of `series/options_oi` rows exist (mid-2027 at the earliest). Plan [011](plans/011-options-oi-levels.md) row 5.

- [ ] TradingView screener evaluation — issue [#21](https://github.com/qte77/analyze-stock-kpi/issues/21)
- [x] Alternative risk-sentiment sources (UBS, AAII, NAAIM, etc.) — issue [#22](https://github.com/qte77/analyze-stock-kpi/issues/22), resolved by [ADR-0005](decisions/0005-sentiment-risk-sources.md) (three-tier source framework)
- [ ] pandas alternatives (Polars, DuckDB, Dask, Modin, etc.) — issue [#23](https://github.com/qte77/analyze-stock-kpi/issues/23)
- [ ] Volatility indices overlay (^VIX / ^VIX9D) — issue [#187](https://github.com/qte77/analyze-stock-kpi/issues/187), deferred pending Part 1 of #100 (F&G subindicator panels, also deferred per session re-evaluation)
- [ ] F&G 9-subindicator panels (narrowed) — issue [#100](https://github.com/qte77/analyze-stock-kpi/issues/100), deferred (9-sparkline grid more visual load than action signal)
- [x] Federal-contractors universe (Tier 0 pipeline: usaspending.gov + EDGAR + yfinance) — shipped via PRs #107 (CIK resolver), #110 (last-filed flags), #123 (Item 3a usaspending client), #125 (Item 3b orchestrator + CLI + workflow). Library-first reorg documented in [ADR-0006 amendment](decisions/0006-federal-contractors-universe.md).
- [ ] Deferred EDGAR product use cases — Form 4 insider momentum [#102](https://github.com/qte77/analyze-stock-kpi/issues/102), 8-K material events [#103](https://github.com/qte77/analyze-stock-kpi/issues/103). (XBRL cross-validation [#101](https://github.com/qte77/analyze-stock-kpi/issues/101) promoted out of deferred — see [plan](https://github.com/qte77/analyze-stock-kpi/blob/815d93b8df3b4f7f5965a50ab24dac5f4d573593/docs/plans/004-xbrl-crossval.md).)

## Out of scope

- CDS spreads (paid data only)
- Paid-API integrations (Tiingo, FMP premium, Alpha Vantage premium, Bloomberg)
- Trade execution (analysis only)
- Published artifacts on PyPI (CNN F&G remains an HTTP fetch from a non-public-API endpoint)

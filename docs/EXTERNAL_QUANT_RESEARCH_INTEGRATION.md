# External Quant Research Integration

Status: reviewed for research reuse. No third-party code or binaries have been copied into AUTOPSY X, and no runtime dependency has been installed.

## 1. Fincept Terminal

Repository: https://github.com/Fincept-Corporation/FinceptTerminal

The upstream project describes a standalone C++20 and Qt6 desktop financial terminal with embedded Python 3.11, market research, analytics, backtesting and algorithmic-trading workflows. Its public repository is licensed under AGPL-3.0.

Recommended AUTOPSY X use:
- Treat it as an optional desktop research and monitoring companion, not as an EA library.
- Evaluate its market-data and research workflows for manual cross-checking of instruments, sessions and macro context.
- Do not link its application code into the MT5 EA or copy modules into the repository without a separate AGPL compatibility review.
- Do not assume its data providers, API access or broker integrations are free, available in Zimbabwe, or compatible with Exness, Weltrade, Deriv or Tickmill. Verify each provider and broker separately.

Installation decision: optional standalone Windows application only. It is not required to build, test or run AUTOPSY X. Do not install it on the trading VPS as a runtime dependency.

## 2. Awesome Quant

Repository: https://github.com/wilsonfreitas/awesome-quant

This is a curated catalogue of quantitative-finance libraries and learning resources, not a single installable package. Use it as a discovery index. Select individual libraries only after checking maintenance, license, Python compatibility, dependency weight, data requirements and whether the capability already exists in AUTOPSY X.

Priority research categories for this project:
- Time-series and statistical validation.
- Market data ingestion and storage.
- Backtesting and transaction-cost modelling.
- Portfolio construction, exposure and risk analysis.
- Technical indicators and microstructure.
- Reproducible research and visualization.

Adoption rule: no bulk installation. Every candidate must have a named use case, isolated tests and a dependency/license review. Avoid duplicating existing MQL5 engines.

## 3. Machine Learning for Trading, 3rd Edition

Repository: https://github.com/stefan-jansen/machine-learning-for-trading

The current repository describes a 27-chapter workflow and nine case studies, including NASDAQ-100 intraday microstructure, crypto perpetuals, FX pairs and CME futures. Its strongest contribution to AUTOPSY X is the research process: point-in-time data, feature construction, transaction costs, risk-aware portfolio construction, walk-forward evaluation, multiple-testing controls, model monitoring and deployment governance.

Recommended use:
- Use the NASDAQ-100 microstructure case study as a research reference for order-flow feature design, subject to the data actually available for our target instruments.
- Use the FX and crypto case studies to shape separate instrument-specific validation, not to assume one model transfers across Forex, metals, crypto and synthetic indices.
- Use the transaction-cost, risk-management and portfolio-construction material to strengthen the Python research harness.
- Keep model fitting and feature selection inside chronological training folds. Preserve a final untouched evaluation set.
- Treat all notebook results as research examples until independently reproduced with our broker's tick data, spread, commission, swaps, slippage and execution constraints.

The repository's current README identifies a second-edition branch as a stable companion for learning individual ML algorithms. Prefer the third edition for the research-to-production process; consult the second edition only when a specific algorithm needs deeper study.

## AUTOPSY X adoption sequence

1. Complete the overnight conditional evaluator's test and statistical-validation gates.
2. Add a reproducible data-ingestion and provenance layer for broker tick data. Record symbol, broker, server time, timezone, bid/ask, spread, commission, swap, sampling gaps and source timestamps.
3. Add instrument-specific feature pipelines. Never treat NASDAQ order-book features as available on a broker CFD or Deriv synthetic index unless the feed actually supplies equivalent observations.
4. Add walk-forward and untouched holdout reporting with dependence-aware uncertainty, family-wise multiple-testing correction and explicit minimum effective sample criteria.
5. Only after independent evidence, expose a research signal to the EA through a versioned, fail-closed interface. The EA remains responsible for account survival, broker constraints and full-ticket lifecycle management.

## Non-negotiable boundaries

- These repositories do not authorize a live strategy or establish profitability.
- No external model can override adaptive account-survival checks.
- No fixed 2% risk ceiling, arbitrary internal position-count cap or partial-close logic is to be introduced.
- Adaptive sizing remains bounded by measured account survival capacity and broker limits.
- Keep ANALYSIS_ONLY as the default mode.
- No new indicator or execution engine should be added where an equivalent engine already exists.
- No external code is copied until its exact license, attribution and compatibility are reviewed.

## Upstream references

- Fincept Terminal README and license: https://github.com/Fincept-Corporation/FinceptTerminal
- Awesome Quant catalogue: https://github.com/wilsonfreitas/awesome-quant
- Machine Learning for Trading, 3rd Edition: https://github.com/stefan-jansen/machine-learning-for-trading
- ML4T NASDAQ-100 microstructure case study: https://github.com/stefan-jansen/machine-learning-for-trading/tree/main/case_studies/nasdaq100_microstructure
- ML4T FX case study: https://github.com/stefan-jansen/machine-learning-for-trading/tree/main/case_studies/fx_pairs
- ML4T crypto perpetuals case study: https://github.com/stefan-jansen/machine-learning-for-trading/tree/main/case_studies/crypto_perps_funding


## 4. AUTOPSY X source-level overlap audit

This section maps the upstream research methods to the existing AUTOPSY X code. It is a source-level mapping, not a native MT5 execution trace.

### Existing capabilities to reuse

| ML4T research concept | Existing AUTOPSY X capability | Adoption decision |
|---|---|---|
| Tick and quote behaviour | `CMarketData`, `CMomentumEngine`, `CMicrostructureEngine` | Reuse existing tick buffer, tick-arrival velocity/acceleration, spread state and quote behaviour. Do not add a second tick-velocity engine. |
| Inferred order flow | `COrderFlowEngine`, `CFootprintEngine`, `CVolumeProfileEngine`, `CPulseEngine` | Reuse existing tick-classified flow and volume-profile outputs. These are not equivalent to exchange-native aggressor-side order flow or a full order book. |
| Liquidity and sweep context | `CLiquidityEngine`, structure and session-level engines | Reuse existing swing/equal-level, PDH/PDL/PWH/PWL, session levels and sweep/rejection state. Do not create a duplicate liquidity detector. |
| Trend, volatility and regime | `CMomentumEngine`, `CRegimeEngine`, volatility and higher-timeframe components | Reuse current features. Research new statistical properties offline first; do not relabel existing indicators as new independent evidence. |
| VWAP and intraday context | `CVWAPEngine`, advanced VWAP and session components | Reuse existing VWAP readings. Test incremental information after costs before assigning another score contribution. |
| Spread and execution costs | spread-cost, execution-quality and broker-compatibility components | Extend the research data contract with measured commission, swap, slippage and quote-age data. Do not substitute a generic fixed spread for instrument-specific execution records. |
| Portfolio dependence | portfolio-correlation and account-risk components | Reuse the existing correlation observations. Research outputs must not override the account-survival coordinator or broker constraints. |

### What the upstream case studies do not give us

- The NASDAQ-100 case study's 15-minute AlgoSeek TAQ-derived data and measured relative spreads are not a substitute for our broker's bid/ask tick history.
- The EA's inferred tick direction is not exchange-native order-book imbalance. A heatmap or depth approximation must not be represented as verified market depth unless the broker supplies and the EA successfully subscribes to real depth updates.
- No source-level evidence reviewed here establishes consistent depth availability across Exness, Weltrade, Deriv and Tickmill, especially for synthetic indices.
- FX daily features, NASDAQ equity intraday features and crypto funding features have different clocks, labels, costs and market mechanics. They must remain separate research cohorts.
- The existing overnight evaluator is quote-based. It cannot validate order-book hypotheses without a separate, timestamped depth dataset.

### Required per-instrument research record

Before a feature is admitted to a conditional cohort, its dataset must identify:

1. Broker, account/server environment, exact symbol and asset class.
2. Source clock, original timestamp, UTC-normalized timestamp and timezone conversion rule.
3. Bid, ask, spread, quote age, missing intervals and duplicate policy.
4. Tick or bar sampling method, timeframe, completed-bar rule and session definition.
5. Per-observation commission per lot per round trip (account-currency units), signed long/short swap per lot per rollover (account-currency units), point size and round-trip slippage in points. Historical cost values may change over time and must remain timestamp-aligned.
6. Feature name, units, calculation version, source observations and the latest time the feature became available.
7. Label definition, entry/exit quote convention and the exact cost deductions used in net return.

A dataset missing a material field must be marked unavailable for that experiment, not filled with an assumed value.

### Engineering decision

The next implementation target is a broker-tick data provenance and quality contract for the Python research harness. It should validate instrument identity, timezone normalization, bid/ask integrity, quote freshness, sampling gaps and explicit cost fields before any feature calculation. Keep this work in Python research only. Do not wire a new MQL5 signal, add another indicator, or change execution authority based on this research mapping.

The existing conditional cohort evaluator remains exploratory. Its training-set winner and adjusted p-value are not evidence of a deployable edge. Every candidate must survive later chronological folds, cost stress, an untouched final holdout and instrument-specific replication before any EA interface is considered.

## 5. Upstream license verification

The ML4T repository's current `LICENSE` file states MIT. Any copied or adapted code must retain its copyright and license notice. The Fincept Terminal repository is AGPL-3.0 and remains an optional standalone application, not an AUTOPSY X code dependency. Awesome Quant remains a catalogue; each individual library requires its own license and maintenance review.

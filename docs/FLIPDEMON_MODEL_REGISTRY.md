# AUTOPSY X / FlipDemon Extreme Model Registry

**Branch:** `claude/autopsy-flipdemon-extreme-l4ei3d`  
**Latest wiring audit baseline:** `66bd62304575a2c0e1414c6dba1a9c6c7526b7ff`  
**Registry refresh commit:** `58f84311f754d11244c51590cab5e085edf8ecd1`  
**Scope:** architecture and implementation registry for the 250 model capabilities catalogued in the project discussion.  
**Change type:** documentation only. No MQL5 source, inputs, scoring, risk, execution, or dashboard behaviour is changed by this registry.

## 1. Engineering decision

The 250 names are a capability inventory, not a specification for 250 independent engines. Implementing each as a separate class would duplicate data acquisition, indicators, regime classification, signal scoring, and execution permissions.

AUTOPSY X will use a small number of authoritative engines. Each model is a calculation, feature, state machine, diagnostic, or hypothesis owned by one engine. Models may consume shared snapshots, but must not independently recalculate the same definition or authorize orders.

The governing flow remains:

`DATA → SNAPSHOT → MARKET STATE → EVIDENCE → DECISION → RISK AUTHORITY → EXECUTION → POSITION LIFECYCLE → AUDIT`

The existing FlipDemon pipeline remains recognisable:

`SCAN → SCORE → ATTACK → MANAGE → FLIP → EXIT → REASSESS`

The first diagram is the system contract. The second is the strategy workflow.

## 2. Six authorities

| Authority | Owns | Must not do |
|---|---|---|
| Market Data and Intelligence | Broker-normalized data, snapshots, structure, liquidity, VWAP, volume, order flow, volatility, sessions, cross-asset context | Submit orders or size positions |
| Evidence and Model Arbitration | Model outputs, freshness, confidence, disagreement, confluence, evidence quality | Recalculate upstream indicators or bypass risk |
| Decision and Trade Thesis | Direction, setup qualification, entry timing, flip thesis, trade permission request | Override risk or broker preflight |
| Account Risk Authority | Aggregate stop-risk, reservations, equity ceiling, drawdown locks, margin and exposure constraints | Be overridden by strategy confidence or margin appetite |
| Execution and Position Lifecycle | Broker preflight, order submission, fill confirmation, persistence, reconciliation, multi-position and campaign management | Assume an order filled or release uncertain exposure |
| Research, Telemetry and Model Health | Journals, attribution, diagnostics, drift, ablation, replay, benchmarks and dashboard evidence | Feed unvalidated research directly into live permissions |

There is one authoritative implementation for each calculation definition, one final decision path, one account risk authority, and one broker execution path.

## 3. Model registry status vocabulary

Every capability must carry one of these statuses in future implementation tracking:

- **LIVE-VERIFIED:** proven by tracing a current call path from an EA event handler to the calculation and its consumer.
- **INCLUDED-UNVERIFIED:** the header is included in the main EA, but runtime invocation and consumer impact have not been traced.
- **DORMANT:** source exists but is not reachable from the active event path.
- **OBSERVATIONAL:** calculated and logged, but cannot change entry, sizing, exit, or permission.
- **RESEARCH:** experimental hypothesis requiring data-quality review and chronological testing.
- **GAP:** no verified implementation found.
- **REJECTED / OUT-OF-SCOPE:** intentionally excluded from this instrument and strategy scope.

A file existing on disk, an include statement, a passing Python test, or a dashboard label is not proof that a model is active in live decisions. A model is LIVE-VERIFIED only after its producer, call site, consumer, data freshness, and permission boundary are traced.

## 4. Capability ownership map

The 250-item discussion inventory is consolidated into the following authoritative families. Individual catalogue names are submodels or outputs inside these families, not separate trading engines.

### A. Price delivery and institutional structure
**Owner:** Structure and Price-Delivery family.

Includes swing and internal/external structure, BOS, CHoCH, MSS, displacement, CISD, trend sequence, dealing ranges, order-block and breaker lifecycle, FVG lifecycle, mitigation, premium/discount/equilibrium, OTE, and market-maker delivery hypotheses.

**Existing source candidates:** `StructureEngine.mqh`, `PurePriceAction.mqh`, `W1InstitutionalDirection.mqh`, `D1InstitutionalLevels.mqh`, `PremiumDiscountEngine.mqh`, `FairValueGapEngine.mqh`, `OrderBlockEngine.mqh`, `MarketMakerModelEngine.mqh`.

**Rule:** preserve each concept's operational definition. A structure pivot, liquidity pivot, and dealing-range anchor may share a primitive only when tie handling, confirmation, chronology, and invalidation semantics are explicitly equivalent. Do not collapse different definitions into one generic swing engine.

### B. Liquidity and reference levels
**Owner:** Liquidity Intelligence family.

Includes BSL/SSL, EQH/EQL, internal/external range liquidity, liquidity pools, sweeps, raids, inducement, stop-run proxies, session extremes, PDH/PDL/PWH/PWL, liquidity voids, and liquidity shock observations.

**Existing source candidates:** `Liquidity.mqh`, `LiquidityScoreEngine.mqh`, `DailyExtremeProjectionEngine.mqh`, `D1InstitutionalLevels.mqh`, `W1InstitutionalDirection.mqh`, `AdvancedSessionORBEngine.mqh`.

**Rule:** completed-period reference prices should come from a timestamped shared snapshot where their definitions match. Missing, stale, or forming-period data must remain unavailable, never silently substituted.

### C. VWAP and price-location intelligence
**Owner:** VWAP family.

Includes rolling VWAP, session VWAP, anchored and swing-anchored VWAP, multi-timeframe readings, deviation bands, VWAP residuals, mean-reversion distance, and trend-location context.

**Existing source candidates:** `VWAPEngine.mqh`, `AdvancedVWAPIntelligence.mqh`, `VWAPResidualSampler.mqh`, `OrnsteinUhlenbeckResearch.mqh`.

**Rule:** one canonical VWAP calculation per anchor/timeframe definition. A different anchor or timeframe is a separate configured instance of the same lifecycle, not a second implementation with different hidden assumptions. Swing-anchor detection must publish the anchor timestamp and reason.

### D. Volume, order flow and microstructure
**Owner:** Flow and Microstructure family.

Includes tick direction, tick imbalance, spread state, CVD proxies, footprint estimates, volume profile, POC/value area/HVN/LVN, market depth, order-flow imbalance, Hawkes event intensity, pulse, heatmap, volume expansion/exhaustion, and market participation.

**Existing source candidates:** `Microstructure.mqh`, `OrderFlow.mqh`, `VolumeProfile.mqh`, `Footprint.mqh`, `Heatmap.mqh`, `Pulse.mqh`, `TickDirectionEngine.mqh`, `HawkesEventIntensity.mqh`, `InformationContentEngine.mqh`.

**Rule:** feed provenance is mandatory. Spot FX tick volume, broker DOM, and inferred aggressor flow are broker-specific proxies, not consolidated exchange order flow. Unavailable depth must produce DATA_UNAVAILABLE, not synthetic liquidity.

### E. Trend, momentum and directional context
**Owner:** Trend and Momentum family.

Includes momentum/acceleration/exhaustion, VP-MACD, AlphaTrend, MFI, EMA 38/62 pullback, Ultimate Trend Alpha, SuperTrend variants, UT Bot, TMA, adaptive trend posture, H4 breakout, and continuation intelligence.

**Existing source candidates:** `Momentum.mqh`, `Regime.mqh`, `AdvancedTrendSuite.mqh`, `H4TrendBreakoutEngine.mqh`, `VPMACD.mqh`, `ContinuationIntelligence.mqh`, `ShadowRiverEngine.mqh`.

**Rule:** the Advanced Trend Suite must reuse the existing R1-R8 regime classifier. Do not add another trend or regime classifier just to host a new indicator. New indicators remain observational until ablation proves incremental value.

### F. Volatility, regime and market state
**Owner:** Market State and Regime family.

Includes trend/range/breakout/mean-reversion/chaotic/unsafe states, volatility compression/expansion, ATR state, seriality, efficiency ratio, autocorrelation, variance ratio, regime age/stability, transition probability, and state snapshots.

**Existing source candidates:** `Regime.mqh`, `MacroRegime.mqh`, `VolatilityEngine.mqh`, `RegimeIntelligenceEngine.mqh`, `RegimeClassifierEngine.mqh`, `RegimeResearchJournal.mqh`, `AntiChop.mqh`.

**Known extension candidates:** trend efficiency and run-length statistics; serial-correlation and variance-ratio features; regime confidence, age, stability and transition probability. Extend existing regime/volatility ownership instead of creating parallel classifiers.

### G. Sessions, time and event context
**Owner:** Session and Event Context family.

Includes Asia/London/New York windows, kill zones, macro windows, Silver Bullet, session transitions, opening ranges, gap hour, rollover, daily/weekly opens, economic-calendar surprise, and event-risk context.

**Existing source candidates:** `AdvancedSessionORBEngine.mqh`, `DailyExtremeProjectionEngine.mqh`, `NewsDefense.mqh`, `GapIntelligenceEngine.mqh`, `GapWindowAnalytics.mqh`.

**Rule:** distinguish New York local time, UTC, and broker-server time. Every session feature must declare its time basis and DST policy. Calendar-dependent features require a source-coverage and latency study before becoming a gate.

### H. Quantitative/statistical research
**Owner:** Quant Research family.

Includes Ornstein-Uhlenbeck residual diagnostics, half-life, z-score, mean reversion, return distribution, volatility clustering, correlation, cross-asset relationships, information transmission, market memory, state transitions, and reflexive metrics.

**Existing source candidates:** `OrnsteinUhlenbeckResearch.mqh`, `VWAPResidualSampler.mqh`, `ReflexiveMetrics.mqh`, `MacroRegime.mqh`, and the Python research pipeline.

**Rule:** statistical outputs must declare sample count, window, timestamp, data provenance, missing-data state, and whether the estimate is descriptive or predictive. Research outputs cannot authorize a trade by themselves.

### I. Ensemble, evidence arbitration and trade thesis
**Owner:** Evidence Arbitration and Decision family.

Includes directional scores, confidence, confluence, setup quality, opportunity ranking, strongest-setup selection, disagreement, false-breakout suppression, adaptive thresholds, reversal probability, flip confirmation, and reassessment.

**Existing source candidates:** `SignalScore.mqh`, `CompositeDirection.mqh`, `EvidenceArbitrationEngine.mqh`, `InstitutionalEvidenceAdapter.mqh`, `ExecutionEligibility.mqh`, `FlipEngine.mqh`, `AdaptiveFlipEngine.mqh`, `AccountFlipEngine.mqh`.

**Rule:** all evidence must be normalized to a common contract: direction, strength/confidence, timestamp, source timeframe, validity, expiry, and reason. Correlated indicators must not be counted as independent votes. Disagreement should reduce confidence or block permission; it must not be averaged away without a defined policy.

### J. Risk, execution, lifecycle and exits
**Owner:** Risk Authority and Execution/Lifecycle families.

Includes account-wide stop-risk, position sizing, margin utilisation, drawdown protection, reservations, distributed ledger, expiry/reconciliation, uncertain outcomes, broker preflight, spread/slippage/latency, order idempotency, partial fills, multi-position recovery, pyramiding, virtual exits, campaign lifecycle, partial close, break-even, trailing, and emergency exits.

**Existing source candidates:** `AccountRiskCalculator.mqh`, `DistributedRiskCoordinator.mqh`, `RiskEngine.mqh`, `MarginGuard.mqh`, `EmergencyControls.mqh`, `ExecutionEngine.mqh`, `ExecutionLatencyProfiler.mqh`, `ExecutionQualityJournal.mqh`, `ExecutionAnomalyMonitor.mqh`, `TradeLifecycle.mqh`, `TradeReconciliation.mqh`, `RestartRecovery.mqh`, `VirtualExitRegistry.mqh`, `HedgingPartialCloseLedger.mqh`, `HedgingFullCloseLedger.mqh`, `PyramidEngine.mqh`, `PyramidCampaignRegistry.mqh`, `HedgingPositionManager.mqh`, `HedgingCampaignLifecycle.mqh`, `PositionStateRegistry.mqh`, `EntryEngine.mqh`, `ExitEngine.mqh`.

**Rule:** risk authority is independent of strategy confidence, margin profile, and execution aggression. The main EA source inspected at baseline states that the account-wide stop-risk ceiling is fixed at 2.0% in `AccountRiskCalculator.mqh`; that invariant must be tested at the coordinator boundary and must not be replaced by an input. Unknown broker outcomes retain exposure reservations until reconciled. A retry must be idempotent.

### K. Model health, attribution, audit and operations
**Owner:** Research, Telemetry and Integrity family.

Includes trade autopsy, explainability, performance attribution, drawdown analytics, model drift, edge decay, self-falsification, data integrity, state persistence, audit trail, resource monitoring, and benchmark telemetry.

**Existing source candidates:** `TradeAutopsy.mqh`, `Statistics.mqh`, `IQ200Telemetry.mqh`, `MarketSnapshotRecorder.mqh`, `ExecutionQualityJournal.mqh`, `RegimeResearchJournal.mqh`, `PerformanceAttribution.mqh`, `DrawdownAnalytics.mqh`, `ExplainabilityEngine.mqh`, `ExplainabilityLog.mqh`, `DataIntegrity.mqh`, `BrokerCompatibility.mqh`.

**Known extension candidates:** feature drift, prediction-error tracking, model-specific edge decay, explicit failure-mode classification, and resource/latency budgets. A health failure may reduce or revoke permission through the central permission path; it must not create a second risk authority.

## 5. Research candidates requiring explicit validation

These names are not permission to activate them. They require a research protocol and a measurable incremental-value result:

- Elliott Wave structure and oscillator variants.
- Adaptive SuperTrend, UT Bot, TMA Overlay and additional moving-average variants.
- Swing-anchored and dynamic swing-anchored VWAP variants where the anchor contract is not already covered.
- OU-based residual/half-life extensions.
- Hawkes event-intensity features.
- Causality/information-transmission estimates.
- Market-memory nearest-neighbour retrieval.
- Shock DNA and state-transition models.
- Model disagreement, model health and self-falsification.
- Reflexivity features.

For each candidate: define the hypothesis, exact formula, source data, sample minimum, missing-data behaviour, look-ahead controls, baseline, chronological train/test split, transaction costs, and ablation test. A candidate is promoted only if it improves a predeclared out-of-sample metric without worsening risk or operational reliability.

## 6. Build order

### Phase 0 — Current-branch truth audit
1. Recompute the include graph and global-instance map from the current branch head, not from an older wiring report.
2. Trace each included engine from `OnInit`, `OnTick`, `OnTimer`, and `OnTradeTransaction` to its actual consumers.
3. Mark each model LIVE-VERIFIED, INCLUDED-UNVERIFIED, DORMANT, OBSERVATIONAL, RESEARCH, GAP, or OUT-OF-SCOPE.
4. Reconcile the model registry with the current source and tests.
5. Verify the two separate mode controls. At the inspected baseline, `InpMode = AX_MODE_AGGRESSIVE` selects strategy aggression and stop-risk sizing, while `InpExecutionMode = AX_EXEC_ANALYSIS_ONLY` is the separate execution control that prevents order submission. The ANALYSIS_ONLY execution default is present. Do not confuse the two inputs or change either without an explicit policy decision.
6. Verify the 2.0% account-wide stop-risk invariant against the actual coordinator and persisted-state migration.

### Phase 1 — Shared data contracts
1. Standardize timestamped market snapshots and freshness/validity flags.
2. Standardize model evidence records.
3. Standardize unavailable, stale, conflicting, and invalid states.
4. Add source provenance and timeframe metadata.
5. Prevent repeated CopyRates/CopyBuffer and duplicate indicator handles where the source definition is identical.

### Phase 2 — Market-state consolidation
1. Extend the existing regime and volatility owners.
2. Add efficiency/seriality features only after real-data availability is proven.
3. Keep market state descriptive until a separate permission policy is tested.
4. Add chronological fixtures for gaps, stale bars, DST boundaries, and regime transitions.

### Phase 3 — Evidence arbitration
1. Normalize model outputs.
2. Measure dependence between evidence sources.
3. Implement disagreement and confidence calibration.
4. Keep unvalidated model weights at zero.
5. Require a single trade-thesis object to pass to the risk authority.

### Phase 4 — Execution and lifecycle proof
1. Prove reservation, idempotency, uncertain outcome, restart recovery, and reconciliation invariants.
2. Prove per-position and campaign state recovery.
3. Prove partial-close and multi-position exit orchestration.
4. Benchmark request rate, latency, slippage, spread, and broker constraints on controlled demo accounts.

### Phase 5 — Research promotion
1. Run chronological replay with realistic spread, commission, swap and slippage.
2. Use train, validation, and untouched out-of-sample windows.
3. Run model ablation and feature-dependence analysis.
4. Reject models that add no stable incremental information.
5. Promote a model only through a separately reviewed change with rollback.

## 7. Hard acceptance gates

- No duplicate authoritative implementation of the same calculation.
- No model may call `CTrade`, modify positions, or change risk state outside its assigned authority.
- No evidence record without timestamp, timeframe, validity and provenance.
- No look-ahead: formation, confirmation, and invalidation use only information available at the decision timestamp.
- No stale or missing data silently converted into neutral or bullish/bearish evidence.
- No model can bypass broker preflight, execution eligibility, or the account-wide risk authority.
- The fixed 2.0% aggregate stop-risk ceiling remains immutable unless the product owner explicitly changes the governing policy in a separate decision.
- ANALYSIS_ONLY must be the release-safe default for an analysis branch. Any non-analysis mode requires deliberate user opt-in and visible risk configuration.
- MQL5 hygiene: `#property strict`, include guards, explicit casts, validated indicator handles and `CopyBuffer` results, handle release, bounded arrays, and no unowned shared globals.
- Validation claims must be labelled correctly: source audit, static checks, Python tests, native MetaEditor compile, MT5 Strategy Tester, demo forward test, and live validation are different evidence classes.

## 8. Immediate next action

The current-branch event-path audit has now been regenerated in `docs/MODULE_WIRING.md` against source baseline `66bd62304575a2c0e1414c6dba1a9c6c7526b7ff`. It confirms 83 direct AutopsyX includes, a live `OnTradeTransaction` handler, a primary scorer using the canonical momentum/microstructure/liquidity/regime inputs, and a separate institutional evidence shadow result. The next task is to generate the transitive include/call graph and protect these boundaries with source-contract tests.

No production model should be newly activated until that audit identifies the true live path, the execution-mode default discrepancy is resolved, and the risk invariants are verified.

## 9. Evidence boundary

At the audited baseline, the main EA has 83 direct AutopsyX include directives and calls component methods across its initialization, tick, timer, trade-transaction and deinitialization paths. Inclusion alone does not prove that a component changes the trade score or grants execution permission. The current wiring map distinguishes the primary score path from shadow, observational and research components. The repository's own status documentation distinguishes source-built, Python-tested, real-data-tested, MetaEditor-compiled, Strategy-Tested, forward-tested and live-validated states. This registry preserves those distinctions.

No profitability, HFT throughput, native MQL5 compilation, Strategy Tester, demo-forward, or live-broker result is asserted by this document.


## ONNX shadow intelligence

- Status: INCLUDED-UNVERIFIED. The MQL5 inference adapter and guarded embedded-resource integration are present; no trained ONNX binary is committed.
- Serving contract: one float32 input tensor `[1,12]`, one float32 output tensor `[1,5]`. The exact closed-bar OHLC feature order and normalisation are specified in `docs/ONNX_SHADOW_INTELLIGENCE.md`.
- Outputs are observational only: direction-up, trending-regime, continuation, reversal and execution-difficulty scores.
- The option is disabled by default. Enabling it without the embedded model build definition fails initialization rather than silently running without the requested model.
- The adapter has no trade, position, stop, lot-sizing, campaign-exit or risk authority. Its predictions are not connected to the primary scorer.
- Promotion requires a real artifact, tensor/operator compatibility on the target MT5 terminal, Python/MQL5 feature parity, chronological walk-forward and untouched out-of-sample evidence, calibration, latency and drift checks.

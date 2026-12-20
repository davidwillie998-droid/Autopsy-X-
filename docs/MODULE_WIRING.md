# FlipDemon Extreme Module Wiring Audit

**Branch:** `claude/autopsy-flipdemon-extreme-l4ei3d`  
**Audit baseline commit:** `66bd62304575a2c0e1414c6dba1a9c6c7526b7ff`  
**Main EA:** `MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5`  
**Main EA blob inspected:** `467dc0e7408f4fad40bfa60b25d076a5f8d8d3e6`  
**Method:** source-level inspection of direct include declarations, global component declarations, and calls reachable from `OnInit`, `OnTick`, `AxProcessTick`, `OnTimer`, `OnTradeTransaction`, and `OnDeinit`. This is not a native compiler or runtime trace.

## 1. Critical corrections to the previous wiring map

The previous `MODULE_WIRING.md` was explicitly tied to commit `805ac80`. Its headline counts and conclusions are no longer valid.

The current main EA has:
- **83 direct AutopsyX include directives**, not 25.
- A defined `OnTradeTransaction` handler. The prior claim that this handler did not exist is false for this baseline.
- A much larger event-driven component graph, including market intelligence, risk coordination, recovery, multi-position lifecycle, execution telemetry and reconciliation components.
- `OnTick` delegates to `AxProcessTick`; the main decision path is therefore inside that function, not directly in the short event handler.

Do not reuse the old 24-live / 28-dormant classification. Recompute it from the source baseline before making further architecture or release claims.

## 2. Event topology

| Event | Current responsibility established by source inspection |
|---|---|
| `OnInit` | Initializes broker compatibility, market data, risk coordinators, strategy engines, research/telemetry journals, recovery stores, hedging lifecycle and dashboard. Performs startup reconciliation and protection checks. |
| `OnTick` | Calls `AxProcessTick()` and records tick timing. |
| `AxProcessTick` | Updates market state, evaluates strategy evidence and scores, manages existing positions, checks risk and execution eligibility, and reaches the entry/exit decision paths. |
| `OnTimer` | Performs deferred reconciliation, reservation resolution, markout processing, telemetry flushing, market-depth refresh and dashboard rendering. |
| `OnTradeTransaction` | Marks account exposure dirty; observes broker request outcomes; processes confirmed deal/order history; queues deferred risk reconciliation; records telemetry and execution feedback; handles campaign close/reversal safeguards. |
| `OnDeinit` | Flushes journals/telemetry, reports execution diagnostics, releases resources and shuts down coordinators. |

### OnTradeTransaction boundary

The handler exists and is materially used. It does not perform HTTP or file I/O inside the callback. It marks the aggregate-risk snapshot for refresh and defers ambiguous reservation resolution to timer-driven reconciliation. Entry deals mark pyramid state as needing reconciliation. Confirmed exit history can finalize a campaign only after the position is flat and close financial history is available. Netting reversal events are quarantined rather than treated as ordinary closes.

This establishes source-level wiring, not proof of correct behaviour against every broker transaction ordering. That still requires native MT5 testing and controlled broker simulation.

## 3. Decision path and authority boundaries

The source-level decision sequence inside `AxProcessTick` is broadly:

1. Refresh market data and broker-sensitive observations.
2. Reconcile existing positions, campaign state and account-wide risk.
3. Update momentum, microstructure, gap, regime, volatility, structure, liquidity, volume, VWAP and session components.
4. Build institutional evidence snapshots.
5. Evaluate the primary score with `g_scorer.Evaluate(g_md,g_mom,g_micro,g_liq,g_regime)`.
6. Add configured trend-suite evidence and apply higher-timeframe direction checks.
7. Manage open-position exits and protective stops.
8. Run account-risk evaluation, flip checks, entry preflight and sniper timing.
9. Submit/modify orders only through the execution path, subject to the execution-mode and risk controls.

This is a call-path summary, not a claim that every component above contributes an independent vote. Several are management, diagnostic or supervisory components.

### Primary decision and execution components called from the event path

- `g_scorer`: primary score calculation.
- `g_mom`, `g_micro`, `g_liq`, `g_regime`: primary score inputs.
- `g_alphaTrend`, `g_mfi`, `g_slingshot`, `g_ultimateTrendAlpha`: configured trend-suite reads/evaluation.
- `g_w1Institutional`, `g_d1Institutional`, `g_h4TrendBreakout`: higher-timeframe context and direction constraints.
- `g_flip`, `g_chop`: flip and cooldown controls.
- `g_entryEngine`, `g_sniper`: preflight and entry timing.
- `g_accountRisk`, `g_distributedRiskCoordinator`, `g_risk`, `g_marginGuard`, `g_emergency`: account risk, reservation/reconciliation, strategy risk and emergency controls.
- `g_exec`, `g_exit`: broker execution and exit management.

## 4. Active call-path components

"Called" means a method is invoked from one or more inspected event functions. It does not automatically mean the component changes the final trade score or grants execution permission.

| Family | Components with event-path method calls | Observed role |
|---|---|---|
| Market data and cost | `g_md`, `g_brokerCompatibility`, `g_spreadCost`, `g_micro` | Data acquisition, broker constraints, spread and microstructure observations |
| Momentum and trend | `g_mom`, `g_alphaTrend`, `g_mfi`, `g_slingshot`, `g_chandelier`, `g_shadowRiver`, `g_ultimateTrendAlpha`, `g_vpMacd`, `g_continuationIntelligence` | Updates and selected reads; some are configured as optional or advisory |
| Structure and institutional context | `g_structure`, `g_w1Institutional`, `g_d1Institutional`, `g_premiumDiscount`, `g_orderBlock`, `g_fvg`, `g_marketMakerModel`, `g_dailyExtremeProjection`, `g_h4TrendBreakout`, `g_purePriceAction` | Structure, HTF context, dealing-range location, FVG/OB and diagnostics |
| Liquidity and volume | `g_liq`, `g_volProfile`, `g_footprint`, `g_orderFlow`, `g_pulse`, `g_heatmap` | Liquidity levels, profile/footprint, flow and depth observations |
| Regime and volatility | `g_regime`, `g_regimeHtf`, `g_macroRegime`, `g_regimeIntelligence`, `g_regimeClassifier`, `g_adaptiveMarketRegime`, `g_volatility`, `g_chop` | Regime/volatility state, classification, anti-chop controls |
| VWAP and statistical research | `g_vwap`, `g_advancedVwap`, `g_vwapResidualSampler`, `g_ouResearch` | Canonical VWAP plus additional VWAP/residual research readings |
| Gap and event context | `g_gapIntelligence`, `g_gapExecution`, `g_gapJournal`, `g_gapAnalytics`, `g_newsDefense`, `g_advancedSessionOrb` | Gap assessment, news defense, session/opening-range context and records |
| Evidence and scoring | `g_evidenceArbitrator`, `g_institutionalEvidenceAdapter`, `g_scorer`, `g_compositeDirection` | Primary scoring plus a separate institutional evidence shadow calculation |
| Risk and execution | `g_accountRisk`, `g_accountRiskCoordinator`, `g_distributedRiskCoordinator`, `g_risk`, `g_marginGuard`, `g_emergency`, `g_entryEngine`, `g_executionEligibility`, `g_exec`, `g_flip`, `g_chop`, `g_sniper`, `g_afe`, `g_accountFlip` | Risk decisions, reservations, preflight, execution, flip and account protection |
| Lifecycle and recovery | `g_tradeLifecycle`, `g_tradeReconciler`, `g_restartRecovery`, `g_positionStateRegistry`, `g_virtualExitRegistry`, `g_hedgingPartialCloseLedger`, `g_hedgingFullCloseLedger`, `g_hedgingPositionManager`, `g_hedgingCampaignLifecycle`, `g_pyramidEngine`, `g_pyramidCampaignRegistry` | Position/campaign state, restart and broker reconciliation, multi-position controls |
| Telemetry and operations | `g_marketSnapshotRecorder`, `g_executionLatency`, `g_executionQualityJournal`, `g_executionAnomalyMonitor`, `g_executionFeedback`, `g_iq200Telemetry`, `g_regimeJournal`, `g_autopsy`, `g_stats`, `g_accuracy`, `g_dash` | Observability, performance diagnostics, persistence and dashboard |

The table is a component-family map, not a one-to-one mapping of each header to one class. Confirm exact class ownership in the relevant header before refactoring.

## 5. Explicitly shadow, observational or research-only paths

These components are called, but their current source comments/configuration or consumption path do not justify treating them as independent live signal authorities:

- **Evidence arbitration:** `g_evidenceArbitrator` receives W1, D1 and structure evidence and resolves a result named `shadowResult`. The code labels its output "EVIDENCE SHADOW"; it is logged only when verbose logging is enabled. It is not the primary score authority in the inspected path.
- **Pure price action:** configured as diagnostics; its comments state that it does not affect entries or scores.
- **Broken Peg:** configured as shadow analysis; its outputs are diagnostic, not a separate entry trigger.
- **Swing OU:** configured as observational residual diagnostics. Its result must not be described as a validated predictive edge.
- **Reflexive metrics:** input group explicitly labels these observational.
- **Market Maker model:** input comment labels it observational and its score weight defaults to zero.
- **Daily extreme projection:** input comment labels it observational projection zones, not an independent entry trigger.
- **Market snapshots, journals, telemetry and execution quality feedback:** record/measure state; do not describe them as alpha models merely because they are updated from the event path.
- **Advanced VWAP intelligence:** updated/read in the event path, but its exact effect on score or permission must be verified at each consumer before promoting it from advisory/observational status.
- **Hawkes event intensity:** updated and snapshotted; a downstream decision consumer was not established by this call-path pass. Keep it observational until that consumer is proven.

A method invocation is not proof of score contribution. For every component promoted to a live model, document the producer method, output fields, consuming method, configuration gate, freshness rule, and effect on final decision.

## 6. Included does not mean live

All 83 direct include directives are compiled into the translation unit if their include paths resolve, but some included components may only be used for type declarations, startup, cleanup, diagnostics or research. This audit does not claim all 83 headers are independent live engines.

Likewise, components with no direct object-method call from the six inspected functions may still be used by helper functions called from those functions. A complete transitive call graph requires parsing all local helper functions and each header's internal calls. Do not label a component DORMANT solely from absence in the top-level event-handler text.

## 7. Execution mode and account-risk controls

The source separates two controls:

- `InpMode = AX_MODE_AGGRESSIVE`: strategy aggression and stop-risk sizing mode.
- `InpExecutionMode = AX_EXEC_ANALYSIS_ONLY`: execution mode; the source comment says ANALYSIS_ONLY sends no orders.

Do not conflate these settings. Preserve the analysis-only execution default unless the user explicitly approves a separate execution-policy change.

The active branch must not be described as enforcing a fixed 2.0% account-wide ceiling. The account-risk calculator has an observation-only `Scan()` path and separate monetary approval methods (`EvaluateMonetary` and `EvaluatePendingMonetary`) that accept an externally calculated cash survival budget. The adaptive survival-budget and hybrid lot-allocation modules are present, but their integration into the EA entry pipeline is incomplete.

**Critical integration finding (2026-12-07):** the primary entry path, netting pyramid add path, and pyramid candidate check still call the legacy percentage-based `g_accountRisk.Evaluate(...,g_risk.RiskPercent(),...)` API. That API obtains its snapshot through `Scan()`, which intentionally supplies a zero monetary budget. Its final aggregate-budget check therefore rejects any positive proposed stop-risk. This is a fail-closed integration defect, not an intended risk policy. Do not work around it by restoring a fixed percentage ceiling or by bypassing the account-risk gate.

The post-fill, transaction-reconciliation, distributed reservation, and integrity-lock paths also compare broker exposure with `hardRiskBudgetMoney`. They must receive the same freshly calculated adaptive monetary survival allowance as the pre-trade decision. Until that producer-to-consumer chain is wired consistently, the adaptive monetary policy is not complete and live execution must remain disabled. Preserve `ANALYSIS_ONLY` as the default.

## 8. Machine-readable graph and regression contracts

A reproducible source-derived graph generator now lives at `scripts/generate_flipdemon_wiring_graph.py`. Run it from the repository root:

`python scripts/generate_flipdemon_wiring_graph.py --output artifacts/flipdemon_wiring_graph.json`

It records the direct AutopsyX include list, recognized global declarations, and direct global-object method calls from the six named EA event functions. Its output explicitly labels itself as a direct event-function graph, not a transitive semantic call graph.

`tests/test_flipdemon_model_wiring_contract.py` protects the reviewed baseline and critical architecture boundaries: 83 direct includes, the canonical scorer inputs, shadow-only evidence arbitration, the trade-transaction observer, ANALYSIS_ONLY execution default, and the absence of a fixed 2.0% account stop-risk ceiling.

## 9. Audit limits and next tasks

This pass establishes current event handlers, direct includes, important component method calls and the difference between the primary score and shadow evidence. It does not yet establish:
- the full transitive helper call graph for all 83 headers;
- whether each included header compiles cleanly under the target MetaEditor build;
- whether every indicator handle is released on all failure paths;
- whether all evidence timestamps and data freshness are correct in live broker feeds;
- whether multi-position state is fully recoverable under real restart/fill/partial-close sequences;
- measured HFT throughput, broker latency, slippage or profitability.

### Next technical task

Complete the adaptive monetary risk-policy migration before promoting further models:

1. Trace the authoritative daily-loss, weekly-loss, peak-drawdown, stressed-execution, concentration, open-position, pending-order, and distributed-reservation inputs. Identify their freshness, currency, and persistence guarantees.
2. Build one current survival-budget snapshot from those independently measured capacities. Unknown or stale inputs must fail closed; no percentage-derived fallback or fixed 2.0% wrapper is permitted.
3. Wire the same snapshot into initial entries, pyramid additions, pending orders, post-fill verification, transaction reconciliation, restart recovery, and distributed reservation/settlement.
4. Route lot allocation through the existing hybrid allocator only after the survival budget and opportunity/cost inputs are valid. Keep broker min/max/step/volume-limit and margin checks authoritative.
5. Remove the legacy percentage-based `Evaluate()` calls from all live-capable entry paths. Add regression tests proving that every entry path uses the monetary API and that no fixed percentage or arbitrary position-count cap is reintroduced.
6. Re-run Python/static checks, then obtain native MetaEditor compile and controlled Strategy Tester evidence before any execution-mode change.

The existing direct/transitive source graph and execution-mode contracts remain release requirements. Do not add indicators or promote observational models while the risk-policy integration is incomplete.


## 8. Paper-driven Hasbrouck-style price-impact observation (2026-12-07)

The branch now includes `MQL5/Include/AutopsyX/HasbrouckImpact.mqh`, wired after the accepted-tick order-flow update in `AxProcessTick`.

- Fits a bounded two-variable VAR of quote-mid returns and inferred signed tick-volume flow.
- Uses five lags, an intercept, a bounded 128-tick sample window, and a minimum of 40 usable VAR observations.
- Reports the next-period flow-to-return response and a recursively calculated 12-step cumulative response.
- Re-estimates every four accepted ticks to limit per-tick computation.
- When market snapshots are enabled, attaches the latest fitted response, observation count, and source tick sequence to the accepted-tick replay row. The source sequence exposes fit age during replay.
- Retains volume provenance. Direction is inferred from mid-price changes, so this is a quote-direction proxy, not verified exchange aggressor flow or a full TAQ replication.
- Uses a small ridge term and rejects invalid, under-sampled, or singular fits.
- Has no order, position, risk-sizing, or trade-permission authority. It is observational until out-of-sample replay demonstrates stable incremental information beyond the existing order-flow and microstructure features.

This is an engineering adaptation of the Hasbrouck VAR discussion in Malhotra (2018), pages 5–6. It is not a reproduction of the paper's TAQ experiment. The paper's five-lag OLS example is a research reference, not a universally optimal parameter choice.

**Validation status:** source-level wiring and static invariant checks only. No native MetaEditor compile, numerical parity test, Strategy Tester run, or broker execution validation is claimed. These remain release gates.


## 9. Broker-confirmed execution markout telemetry (2026-12-07)

The branch now includes `MQL5/Include/AutopsyX/ExecutionMarkout.mqh`, wired into the main EA.

- Samples only history-confirmed `DEAL_ENTRY_IN` fills for the EA's configured symbol and magic number.
- Uses the broker deal ticket, position identifier, deal timestamp in milliseconds, actual deal price, actual deal volume, and deal side.
- Measures signed mid-price movement from the actual fill at the first available accepted quote at or after 1, 5, and 15 seconds.
- Positive signed markout means the mid-price moved favorably for the fill direction; negative means adverse movement.
- Stores fill-time callback quote and spread as context. Those callback-time quote fields are not asserted to be the exact quote at the exchange/broker matching instant.
- Writes observations to a separate CSV journal. Duplicate deal callbacks are ignored.
- The pending telemetry buffer is bounded at 512 unresolved fill records. Overflow increments a telemetry drop counter and logs the event; it does not restrict orders, positions, or risk sizing.
- No disk I/O is performed in `OnTradeTransaction`; confirmed fills are queued and observations are written on later accepted ticks.
- The metric is fill-to-mid markout and includes spread paid. It is not pure alpha, not a causal adverse-selection estimate, and not a substitute for decision-price-to-fill slippage analysis.

**Validation status:** source wiring and static invariants only. No native MetaEditor compile, chronological tick replay, synthetic markout unit test, Strategy Tester run, or broker execution validation is claimed. The engine remains observational and does not influence entry, exit, position sizing, or risk controls.


## 10. Adaptive monetary risk migration status (2026-12-07)

The source tree contains `AccountSurvivalBudget.mqh` and `HybridLotSizeIntelligence.mqh`. The former intersects independently measured cash loss-capacity inputs and deducts open, pending, and reserved stop-risk. The latter converts an externally approved monetary allocation into broker-normalized volume, checks stop loss through `OrderCalcProfit`, and applies opportunity, confidence, and all-in-cost gates. Neither module has been shown to be wired into the main EA entry path in this audit.

The calculator's monetary APIs (`EvaluateMonetary`, `EvaluateMonetaryAtEntry`, and `EvaluatePendingMonetary`) are present. The EA's initial-entry and pyramid paths still invoke the legacy percentage-based `Evaluate(...,g_risk.RiskPercent(),...)` API. The base lot calculation also remains `CRiskEngine::CalculateLotSize`, which sizes from `AxRiskPercentForMode()`. Thus the current code still has a percentage-derived sizing path even though there is no fixed 2% ceiling. This is not the requested final adaptive sizing architecture.

### Capacity-source audit

| Survival input | Existing source evidence | Migration status |
|---|---|---|
| Daily loss capacity | `CRiskEngine::RemainingDailyLossCapacityMoney()` calculates remaining account-currency allowance from day-start equity and current equity | Captured by `CAdaptiveSurvivalCapacity::CaptureKnownSources`; re-read during final consistency validation. Not wired into EA entry approval |
| Weekly loss capacity | `CRiskEngine::RemainingWeeklyLossCapacityMoney()` calculates remaining account-currency allowance from Monday-anchored week-start equity and current equity | Captured by `CAdaptiveSurvivalCapacity::CaptureKnownSources`; re-read during final consistency validation. Not wired into EA entry approval |
| Peak drawdown capacity | `CAdaptiveFlipEngine::RemainingDrawdownCapacityMoney()` derives remaining account-currency capacity from persisted peak equity and configured locked-drawdown threshold | Captured by `CAdaptiveSurvivalCapacity::CaptureKnownSources`; re-read during final consistency validation. Not wired into EA entry approval |
| Stressed execution capacity | Spread, slippage, execution latency, markout, and price-impact diagnostics exist in separate components | No validated monetary stress-loss estimator is wired as a survival-capacity producer |
| Concentration capacity | Account exposure scan, symbol/correlation diagnostics, and concentration-related gates exist | No single account-currency concentration capacity producer is wired |
| Open stop risk | `CAccountRiskCalculator::ScanWithBudget` enumerates broker positions and values their stop exposure | Available through the exposure scan |
| Pending stop risk | The same account scan enumerates pending orders and estimates stop exposure | Available through the exposure scan, subject to broker metadata/history completeness |
| Reserved stop risk | `CDistributedRiskCoordinator::ReservationSnapshot()` returns the active reserved-risk total | Captured by `CAdaptiveSurvivalCapacity::CaptureKnownSources`; the gross reserved total is counted once, separate from broker-scanned open and pending exposure. Not wired into EA entry approval |

The EA already defaults `InpMaxOpenPositions`, `InpMaxPositionsPerSymbol`, `InpMaxFlipsPerDay`, and `InpMaxTradesPerRollingPeriod` to zero, and `InpPyramidMaxTiers` to zero. Zero disables those EA-imposed count ceilings. Broker volume, margin, stop-risk, execution integrity, per-position protection, and lifecycle controls remain separate and mandatory. Do not add arbitrary count caps during this migration.

### Survival-budget input integrity contract (2026-12-07)

`SAxSurvivalBudgetInput` now requires a single capture timestamp, a positive maximum age, a live account-currency match, and an explicit known/valid flag for every capacity and committed-exposure input. The calculator rejects future-dated or stale snapshots, currency mismatches, and any unverified source before intersecting capacities. A legitimate zero capacity remains distinguishable from an unavailable value.

This is an integrity improvement to the calculation boundary, not a completed producer integration. Stressed-execution and concentration capacities still have no audited monetary producers. No caller currently supplies the complete timestamped input contract, and the EA entry paths have not yet been migrated to this calculator. Do not populate the missing fields with percentage guesses or proxy correlation values.

### Required producer/consumer contract

A partial `CAdaptiveSurvivalCapacity::CaptureKnownSources()` producer now collects daily, weekly, peak-drawdown, broker-scanned open/pending stop-risk, and distributed reservation amounts. It revalidates account currency, equity, policy capacities, and capture age before publishing the snapshot. It intentionally leaves stressed-execution and concentration capacity unknown. The remaining producer work is to establish defensible monetary policies and calibrated sources for those two fields, then integrate the complete snapshot into entry approval. Unknown, stale, cross-currency, duplicated, or unreconciled inputs must reject new exposure. Do not infer a missing stress or concentration allowance from a convenient percentage.

Only after that contract exists should the EA route the initial entry, pending-order, pyramid, post-fill, restart-recovery, and distributed reservation paths through the same monetary allowance and the existing hybrid lot allocator. The legacy percentage lot calculation and percentage evaluator must then be removed from live-capable sizing/approval paths, not retained as a hidden fallback.

**Validation status:** source inspection only. No code was changed in the risk calculator or EA during this audit. No native MetaEditor compile, Strategy Tester run, or live execution claim is made.


## 11. Partial adaptive survival-capacity collector (2026-12-07)

`MQL5/Include/AutopsyX/AdaptiveSurvivalCapacity.mqh` now provides `CAdaptiveSurvivalCapacity::CaptureKnownSources`. It collects existing account-currency observations without claiming that a complete survival budget is available:

- Daily and weekly remaining loss capacity from `CRiskEngine`.
- Peak-equity drawdown capacity from the persisted AFE peak and configured lockout threshold.
- Open-position and pending-order stop risk from `CAccountRiskCalculator::ScanExposure`, including a same-capture equity consistency check.
- The gross active reservation total from the authenticated coordinator snapshot. It uses `totalReservedRiskMoney` only, not the server's already-netted `remainingRiskMoney`, preventing a second deduction of the same reservations.
- A caller-supplied maximum snapshot age and a common capture timestamp.

The collector now records the worst observed synchronized joint-portfolio loss as `concentrationReserveMoney` in account currency. A verified flat account with no open positions, pending orders or active reservations has no existing concentration claim; missing, stale, changing or unresolved exposure remains unknown. Historical VaR/ES diagnostics are not treated as capacity and do not populate `concentrationReserveMoney` from empirical VaR/ES diagnostics.

Execution stress is a separate reserve. The capture leaves `stressedExecutionReserveKnown` false unless the caller supplies a measured value for the exact final normalized candidate volume and matching account currency. The multi-symbol fresh-entry route now measures account-wide execution stress across open positions, pending remainders and the candidate, then recalculates complete remaining survival allowance before approving candidate stop risk. It remeasures the same final volume immediately before the distributed reservation and stamps the measured reserve into that reservation snapshot.

This connection is not yet universal. Pyramid additions, the single-symbol legacy entry route, and post-fill/restart settlement snapshots still require their own lifecycle-correct execution-stress capture. A missing producer remains a hard LIVE block. The source contracts protect the reserve mapping, account-currency binding, exact-volume approval and fail-closed behavior.

**Validation status:** source changes and regression contracts are committed. GitHub Actions has exposed pre-existing stale assertions in the safety script and portfolio/pyramid contracts; those are being aligned with the current reserve and intent-attributed APIs. Native MetaEditor compilation, MT5 Strategy Tester and broker validation remain outstanding.


## 12. Candidate execution-stress cost estimator (2026-12-07)

`MQL5/Include/AutopsyX/ExecutionStressEstimator.mqh` adds `CExecutionStressEstimator` as a candidate-level account-currency cost estimator. It consumes the existing independent confirmed entry-fill and exit-fill adverse-slippage distributions from `CSpreadCostIntelligence`.

- The entry and exit samples are timestamped when admitted. The estimator rejects missing, future-dated, or stale sample streams and requires the caller's minimum sample count independently for both sides.
- It uses the existing empirical 95th percentile for entry and exit adverse slippage. The percentile is not recalculated from markout data; fill-to-mid markout remains a separate observational measure.
- It applies the two slippage distances adversely to the current executable bid/ask, then uses `OrderCalcProfit` to convert each price displacement for the proposed direction and volume into the account's deposit currency.
- Entry and exit stress costs are returned separately, alongside sample counts, sample timestamps, and total candidate stress cost.
- Missing quotes, invalid prices, failed broker profit conversion, missing account currency, insufficient samples, and stale observations all reject the estimate. There is no zero-cost fallback.
- This is an estimated incremental execution cost for one candidate volume. It is not a monetary survival-capacity limit, does not represent tail loss beyond the observed p95, and does not account for stop gaps, market closure, liquidity exhaustion, or correlated portfolio liquidation.

The estimator has no order authority. It is now called from the EA's candidate-entry path before AFE evaluation and again after final lot/margin normalization for the final thesis EV calculation. When both entry and exit samples meet the configured minimum and freshness checks, the measured account-currency round-trip stress replaces the configured fallback slippage term in AFE's expected-cost model. When the empirical estimate is unavailable, `EMPTY_VALUE` preserves the existing configured fallback; the entry is not blocked solely because the empirical sample window is still warming up. The estimator's cost is not added on top of the same fallback, avoiding double counting. `SAxHybridLotRequest` separately has an explicit `executionStressCostPerLotMoney` input, and `CHybridLotSizeIntelligence` subtracts it from gross reward when calculating net reward-to-risk. That allocator is not yet called by the EA because the complete monetary survival budget and concentration producer remain unfinished. The observed distributions are currently in-memory rolling buffers and reset with the EA; timestamp checks establish age within the current process, not historical persistence or regime representativeness. This is a candidate reward-cost input, not a complete account-wide survival-capacity haircut. A separate policy must determine how execution cost and tail stress are reserved against account capacity before this can contribute to a complete survival budget.

A new source-contract suite, `tests/test_execution_stress_estimator_contract.py`, checks timestamped sample freshness, independent sample sufficiency, adverse conversion through `OrderCalcProfit`, and the absence of order authority.

**Validation status:** source changes and CI contracts added. Native MetaEditor compilation, numerical MQL5 tests, chronological replay, and Strategy Tester validation remain outstanding.


## 13. Candidate-entry execution-stress integration (2026-12-07)

`AutopsyX_FlipDemon_Extreme.mq5` now calls `CExecutionStressEstimator::EstimateCandidate` at two points: before the AFE's initial expected-cost evaluation using the current base volume, and after the final volume/margin adjustments for the thesis-level EV check. The estimate is passed into the corresponding `CAdaptiveFlipEngine` methods.

`CAdaptiveFlipEngine::CalculateExpectedCost` now accepts an optional account-currency execution-stress amount. If a valid measured amount is supplied, it replaces the configured slippage fallback. If the estimator cannot provide a fresh sample-sufficient estimate, the optional value remains `EMPTY_VALUE` and the existing configured fallback remains active. Spread, commission, swap and impact calculations are unchanged. This avoids adding the empirical estimate on top of the same fallback slippage term.

The maximum empirical sample age is configurable through `InpExecutionStressMaxSampleAgeSeconds` (default 86,400 seconds). Each entry and exit observation now retains its own timestamp. The estimator filters the ring buffers to the requested time window, excludes future-dated observations, and requires the configured `InpSpreadCostMinSamples` independently within that window for entry and exit. A recent final sample can no longer make older, stale observations appear fresh. Entry/exit buffers remain bounded in-memory telemetry; they reset on EA restart, so this is not persistent cross-session calibration.

The hybrid allocator's separate execution-stress cost field remains available, but the allocator is deliberately not wired into order sizing until a complete, validated monetary survival budget exists. No change was made to the legacy base lot-sizing or account-risk approval path in this step.

**Validation status:** candidate-entry source wiring and static contracts added. CI must complete. Native MetaEditor compilation, numerical MQL5 tests, chronological replay, Strategy Tester and broker execution validation remain outstanding.

## 14. Portfolio concentration producer audit (2026-12-07)

The next concentration-capacity pass traced the existing account exposure scanner and joint-return engine. It did not add a monetary concentration limit because the current evidence does not support one.

### What the current scanner measures

- CAccountRiskCalculator::ScanPortfolioExposure enumerates broker-confirmed positions and unfilled pending-order remainder, values stop risk through OrderCalcProfit, and groups stop risk by symbol and direction.
- For verified Forex calculation modes, it records signed base-currency and quote-currency notional units using broker contract size and entry price.
- For CFDs, metals, crypto, indices, and synthetic products, it sets currencyMappingComplete=false. It does not infer exposure relationships from ticker names.
- The scan can complete while currencyMappingComplete is false. Any concentration consumer must explicitly reject that incomplete mapping rather than treating it as diversified or zero exposure.

### What the correlation engine measures

CPortfolioCorrelationEngine::BuildJointReturns aligns closed-bar timestamps and emits a separate log return for each symbol in each common scenario. It does not apply current position weights, convert price shocks into account-currency P/L, model pending orders, or estimate liquidation slippage. Its output is not a portfolio cash-loss distribution. Pairwise correlation values are likewise not monetary concentration limits.

### Required implementation contract

A valid monetary concentration producer still needs:

1. A complete position and pending-order inventory with broker-verified symbol metadata. Unknown product mapping must invalidate the result.
2. Position-level scenario valuation using actual direction, volume, contract specifications, synchronized price shocks, and broker-compatible account-currency P/L conversion.
3. Explicit treatment of pending-order activation, stop gaps, execution stress, and correlated liquidation. Historical close-to-close returns alone do not cover these effects.
4. A documented concentration-loss policy or independently approved cash allowance. The model may estimate exposure and tail loss, but it must not invent the policy threshold from a convenient percentage or raw correlation coefficient.
5. A timestamped result in the live account deposit currency, with sample count, latest common scenario time, source coverage, and a fail-closed validity reason.

Until these conditions are met, concentrationCapacityKnown must remain false and CAccountSurvivalBudget::Calculate must reject the snapshot. This is intentional. Do not wire the current currency-unit observations or unweighted joint returns directly into concentrationCapacityMoney.

**Validation status:** source audit and regression contracts only. No concentration allowance was calculated, no risk policy was fabricated, and no EA entry or pyramid path was changed. Native MetaEditor compilation, Strategy Tester validation, and broker execution evidence remain outstanding.

## 15. Position-weighted portfolio scenario valuation (2026-12-07)

Two source components now provide a conservative historical portfolio-loss diagnostic without assigning a policy limit or authorizing trades.

### Position snapshot

CAccountRiskCalculator::CaptureOpenPositionScenarioLegs captures each live position separately, retaining ticket, symbol, direction, volume, and executable liquidation mark (bid for a long, ask for a short). It captures account equity and timestamp with the inventory, then reselects every captured ticket and verifies symbol, direction, and volume before accepting the snapshot. It also rechecks total position count, pending-order count, and account equity. The snapshot rejects missing quotes, invalid position metadata, in-place position mutation, empty portfolios, and any active pending order. It also records each quote's millisecond timestamp and rechecks that timestamp and executable liquidation mark before accepting the inventory; a quote update during capture invalidates the snapshot rather than mixing marks from different market states. Pending activation, gap-through-entry, and unfilled-order scenarios are deliberately not approximated.

### Scenario valuation

CPortfolioScenarioValuation consumes the existing timestamp-aligned joint log-return panel from CPortfolioCorrelationEngine::BuildJointReturns. For each scenario and each live position, it applies that symbol's log return to the position's liquidation mark, then calls OrderCalcProfit from the executable mark to the stressed price. The broker calculation returns P/L in account deposit currency.

The model aggregates only negative position P/L, without allowing gains in one position to offset losses in another. It reports empirical 95% VaR, empirical 95% expected shortfall (mean of the largest five percent of scenario losses), worst observed scenario loss, sample count, position count, and latest common scenario timestamp. It requires at least 20 synchronized scenarios and rejects missing symbols, malformed panels, invalid prices, and failed account-currency P/L conversions.

### Boundaries and limitations

- This is a historical close-to-close repricing diagnostic, not a calibrated forward loss forecast.
- It does not model intrabar paths, stop gaps, market impact, forced liquidation, pending-order activation, or execution stress. The current position snapshot therefore rejects portfolios with pending orders.
- It is a gross adverse-loss statistic. Profitable legs do not offset losing legs, so it is deliberately conservative.
- Empirical VaR/ES are observations, not a concentration policy. They do not populate concentrationCapacityMoney and do not authorize entries.
- Concentration capacity remains unknown until a documented cash allowance or approved policy maps the measured tail loss into an allowable budget. The survival calculator continues to reject unknown concentration input.

**Validation status:** source-contract checks and a deterministic Python mathematical reference suite cover long/short directionality, multi-instrument gross-loss aggregation, account-currency conversion, minimum sample handling, and the declared empirical VaR/ES convention. The reference suite is an independent specification oracle, not a call into MQL5 `OrderCalcProfit`. A native MT5 harness is also provided. Its current multi-symbol case builds a two-column scenario panel, three synthetic position legs (including two positions on one symbol), and independently recomputes each leg through broker `OrderCalcProfit` before comparing VaR, expected shortfall, and worst loss. The second symbol is configurable because broker symbol names differ. The script submits no orders. GitHub Actions run 1682 was triggered for the reference suite and source checks; final workflow status must be verified. No native MetaEditor compilation, MQL5 numerical parity, chronological replay, Strategy Tester run, or broker execution validation is claimed.


## 16. Adaptive survival snapshot consistency guard (2026-12-07)

The partial collector now revalidates account currency and equity after broker exposure and distributed-reservation reads. It rereads daily, weekly, and peak-drawdown cash capacity, then repeats the broker exposure scan and distributed reservation snapshot. The second pass must match the first pass within account-currency tolerance for open and pending stop-risk, reservation totals, and remaining reservation state, and exactly match position, pending-order, and reservation counts. Any failed read, material change, account/policy change, or capture interval beyond the configured maximum age clears every field and rejects the snapshot. This is a best-effort consistency check across separate MT5 and coordinator reads, not an atomic transaction across the broker and remote coordinator. This does not create the missing execution-stress or concentration producers, and it does not authorize orders. The survival budget remains fail-closed until every required input has a validated monetary source.

## 12. Current branch correction and release gates (2026-12-14)

**Branch:** `claude/autopsy-flipdemon-extreme-l4ei3d`  
**Main EA blob:** `307cd588b4bb9e3a768a6c197b2d991f99405ea6`  
**Risk engine blob:** `1a9dd8a030e11950d1c982f30187417236779aea`  
**Adaptive flip engine blob:** `02884d4f502157938301b295087084f6e699ca1d`  
**Adaptive survival capacity blob:** `229d635befb70bb3af1e1622b0aeb707184d4025`

This section supersedes the 2026-12-07 migration statements above where they describe the live entry path as percentage-sized.

### Current sizing authority

- `CRiskEngine::CalculateLotSize()` is deliberately disabled. It returns zero with `LEGACY_PERCENT_SIZING_DISABLED_USE_MONETARY_ALLOWANCE`.
- `CRiskEngine::CalculateLotSizeFromMoney()` sizes from a caller-supplied account-currency allowance, uses `OrderCalcProfit` for the stop-loss amount, normalizes against broker volume rules, and rejects a normalized size that exceeds the allowance.
- Single-symbol entry, multi-symbol entry, and pyramid paths call the monetary sizing APIs. Final account checks use `EvaluateMonetaryWithReservations`.
- `CAdaptiveFlipEngine` now receives the approved monetary risk amount and equity before evaluation. Expected-cost-in-R and risk-of-ruin use that same candidate risk fraction. If it is missing or invalid, the AFE rejects the candidate. Historical average loss and a fixed 1% fallback are no longer substitutes for the current approved amount.
- The active risk engine has no `m_riskPercent` or `m_maxRiskPercent` sizing authority. The old 2% clamp is not present in this sizing path.

### Position and exit policy

- The EA has no `InpMaxOpenPositions`, `InpMaxPositionsPerSymbol`, or fixed exposure-lot count fields in its current main source. Flip-count and rolling-trade-count limits default to zero, which disables those optional frequency caps. Broker volume, margin, monetary stop-risk, spread, execution-integrity and lifecycle checks remain active.
- `CExecutionEngine::ClosePartial()` is a compatibility stub that always rejects. The main EA has no call to it and no partial-close order-submission function.
- Legacy partial-deal journals and restart reconciliation remain so older positions and broker-confirmed history can be accounted for safely. They are not an authorization to submit new scale-outs.
- The main EA has no active call to a break-even or trailing-stop modification manager. Legacy lifecycle fields are retained for recovery compatibility only.
- `AX_EXEC_ANALYSIS_ONLY` remains the default execution mode.

### Newly enforced live-entry safety gate

The source collector can currently establish daily, weekly and peak-drawdown capacity, broker open/pending stop-risk, and distributed reservations. It deliberately leaves `stressedExecutionCapacityKnown` and `concentrationCapacityKnown` false.

The complete `CAccountSurvivalBudget` requires both missing monetary sources. New `AX_EXEC_LIVE` entries and pyramid additions now request the complete budget and fail closed while either source is unknown. Analysis, paper planning and post-fill/restart reconciliation retain the partial measured-capacity path so existing positions can still be observed and reconciled.

This is a deliberate release gate, not a claim that the missing producers have been implemented. Do not bypass it with percentage estimates, fixed reserves, or invented concentration limits.

### Remaining engineering work

1. Implement and validate an account-currency stressed-execution capacity producer using fresh, broker-confirmed entry and exit cost observations, with explicit sample sufficiency and age.
2. Implement and validate concentration capacity from the account's symbol/currency exposure and point-in-time portfolio correlation evidence. Unknown mappings or stale correlation data must remain unavailable.
3. Add numerical tests for both producers and the complete survival-budget intersection, including zero-capacity, stale-data, currency-mismatch, duplicated-reservation and over-capacity cases.
4. Run the Python/static suite and obtain a fresh GitHub Actions result. Native MetaEditor compilation, controlled Strategy Tester runs and broker-side recovery tests remain separate release gates.

**Validation boundary:** source inspection and static invariant design only. No native MetaEditor compile, Strategy Tester result, broker throughput result or profitability claim is made by this update.

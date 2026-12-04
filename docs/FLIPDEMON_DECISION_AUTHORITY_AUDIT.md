# AUTOPSY X / FlipDemon Extreme
# Decision Authority and Transitive Dependency Audit

**Branch:** `claude/autopsy-flipdemon-extreme-l4ei3d`  
**Audit implementation head:** `362f071cf0d5ce5069be2fc2bde8d46fd6c1ad34`  
**Scope:** source-derived dependency closure and live entry decision authority.  
**Change class:** audit tooling, source-contract tests, and dashboard status correction. No trading formula, threshold, risk limit, order policy, or indicator calculation was changed.

## 1. Executive finding

The EA has a single primary score path and a separate composite-direction gate. Both are live in the main entry path. The execution-eligibility check, setup lifecycle, account-wide risk calculator, account reservation flow, and broker execution adapter are also called from the central entry function.

The earlier dashboard declaration that composite direction, eligibility, and lifecycle were still pending was stale. Source inspection proves those components are called. The dashboard flag and its explanatory comment have been corrected to report source integration. It does **not** claim native MT5 runtime validation.

## 2. Transitive include dependency closure

The main EA has **83 direct AutopsyX includes**. All 83 header files were inspected. Their nested local includes resolve back into the same AutopsyX header set. The only external include observed is the MetaTrader standard-library dependency `Trade/Trade.mqh`.

High fan-in shared headers from the inspected nested edges:

| Header | Incoming include references |
|---|---:|
| `Defs.mqh` | 60 |
| `MarketData.mqh` | 11 |
| `Momentum.mqh` | 6 |
| `Regime.mqh` | 6 |
| `Microstructure.mqh` | 4 |
| `StructureEngine.mqh` | 3 |
| `OrderFlow.mqh` | 3 |
| `RiskEngine.mqh` | 3 |

These counts describe include dependencies, not runtime call frequency or indicator duplication.

The generator `scripts/generate_flipdemon_wiring_graph.py` now recursively walks local include dependencies and emits:
- dependency nodes and source-to-target edges;
- per-header fan-in;
- external MetaTrader library dependencies;
- unresolved local dependencies.

The source-contract test requires 83 resolved local nodes, the platform `Trade/Trade.mqh` dependency, and zero unresolved local dependencies. Two spelling forms are normalized by the resolver: local header names such as `Defs.mqh`, and include-root paths such as `AutopsyX/Defs.mqh`.

**Boundary:** this is a complete local include-dependency closure for the 83 directly included AutopsyX headers. It is not a complete semantic MQL5 function-call graph. The generator explicitly retains that limitation.

## 3. Live entry decision path

The source path is:

```text
OnTick
  -> AxProcessTick
     -> CSignalScorer::Evaluate
     -> bounded score-evidence additions
     -> entry trigger (ENTRY / GAP_HOUR / SNIPER / FLIP)
        -> AxAttemptEntry
           -> recovery and persisted-state prerequisites
           -> emergency direction control
           -> foreign-position and CRiskEngine pre-trade checks
           -> session, anti-chop and VWAP direction checks
           -> CCompositeDirectionEngine::Evaluate
           -> higher-timeframe confluence
           -> trade-thesis construction and expected-value calculation
           -> CExecutionEligibility::Check
           -> CTradeLifecycle order-ready transition
           -> account-wide CAccountRiskCalculator evaluation
           -> local account mutex and LIVE distributed reservation
           -> CExecutionEngine::OpenMarket
           -> broker fill confirmation and post-fill reconciliation
```

Primary source locations in `AutopsyX_FlipDemon_Extreme.mq5`:
- `OnTick` delegates to `AxProcessTick`: approximately lines 7988-7993.
- Primary score and bounded score additions: approximately lines 7446-7480.
- Central entry function: `AxAttemptEntry`, beginning around line 3444.
- Composite direction gate: approximately lines 3552-3569.
- Thesis construction and eligibility: approximately lines 3842-3925.
- Account-wide risk evaluation and distributed reservation: approximately lines 3944-3997.
- Broker order submission: approximately line 4033.
- Broker transaction observer: `OnTradeTransaction`, beginning around line 8211.

All entry triggers inspected converge on `AxAttemptEntry`. Gap Hour and initial sniper arming also have their own earlier preflight checks; those checks do not replace the central entry funnel.

## 4. Decision-authority matrix

| Component | Current authority | Verified effect |
|---|---|---|
| `CSignalScorer` | Primary score authority | Builds BUY/SELL score and action from momentum, microstructure, liquidity, with execution-regime permission check |
| Score bonus functions | Bounded evidence additions | Order flow, H4 breakout, ORB, premium/discount, FVG, order block, Market Maker and continuation can add configured evidence under their own guards |
| `CCompositeDirectionEngine` | Final directional confirmation gate | Independently confirms or blocks direction before thesis eligibility |
| `CExecutionEligibility` | Thesis eligibility gate | Direction agreement, risk pre-check, SL/TP validity, minimum 1.2 R:R, positive expected value, and news block |
| `CRiskEngine` | Strategy/account operating guard | Pre-trade permission, exposure, spread and risk state |
| `CAccountRiskCalculator` | Final monetary stop-risk authority | Scans broker exposure and pending orders; enforces immutable 2.0% aggregate stop-risk ceiling |
| `CAccountRiskCoordinator` | Terminal-local serialization | Holds the account mutex around final risk scan and broker request/reconciliation |
| `CDistributedRiskCoordinator` | Cross-instance reservation authority | LIVE-mode reservation, uncertainty marker, settlement and recovery |
| `CExecutionEngine` | Broker request authority | Sends the market order, confirms broker outcome, and avoids blind retry on uncertain results |
| `CTradeLifecycle` | Setup lifecycle state machine | Tracks thesis, validation, risk check, order-ready, submitted, filled and position lifecycle transitions |
| Position/recovery registries | Position state persistence | Restart recovery, per-position virtual exit state, campaign and pyramid records |
| `OnTradeTransaction` | Broker transaction observer | Marks account risk reconciliation pending for all account transactions; handles relevant campaign events |

### 4.1 Composite-direction rules

The composite gate is configured with a 55% minimum vote confidence. Its source applies:

**Hard blocks**
- unacceptable spread;
- anti-chop cooldown;
- high-impact news block;
- missing news data when LIVE mode requires news data.

**Market-state/data check**
- execution-timeframe regime must be tradeable. Unavailable/unsafe regime data fails closed.

**Directional evidence**
- higher-timeframe regime slope;
- execution-timeframe regime slope;
- confirmed structure trend;
- order-flow imbalance;
- canonical VWAP trend;
- VP-MACD state;
- the already blended primary score.

The scorer's momentum, microstructure and liquidity are not counted again as separate composite votes. The composite requires at least three usable inputs and a minimum aggregate vote weight of 1.5. It returns neutral or insufficient evidence rather than inventing votes for missing inputs.

### 4.2 Primary score ownership

`CSignalScorer::Evaluate` receives market data, momentum, microstructure, liquidity and the execution-timeframe regime. It returns zero score and no action when `regime.TradingAllowed()` is false.

The main EA then applies separately guarded score additions. Those additions are not new independent scoring engines. They are bounded evidence contributions to the same `SAxScore` object.

### 4.3 Risk and execution ordering

The thesis eligibility gate is not the final account-wide risk approval. After eligibility, the central entry path acquires the account mutex, evaluates current account-wide stop risk, and, in LIVE mode, obtains a distributed reservation and writes an uncertainty marker before broker submission. A failed/uncertain broker outcome is reconciled rather than blindly resent.

The 2.0% account-wide stop-risk ceiling remains immutable in `AccountRiskCalculator.mqh`. `ANALYSIS_ONLY` remains the default execution mode.

## 5. Observational and non-authoritative models

The following are not promoted to independent trade-permission authorities by this audit:

- Institutional evidence arbitration remains a shadow result.
- Advanced VWAP intelligence is updated and logged as observational; no final score or permission consumer was established in this path.
- Adaptive market-regime posture is updated/read for research and logging; it is not the hard permission gate.
- Ornstein-Uhlenbeck research remains observational.
- Pure price action remains diagnostic.
- Broken Peg remains shadow analysis.
- Reflexive metrics remain observational.
- Ultimate Trend Alpha is evaluated, but this pass did not establish a contribution to the primary score or composite permission.

A component being included, initialized, updated, or logged does not by itself grant it decision authority.

## 6. Market-condition permission finding

The live hard market-state check is the existing `CRegimeEngine` path. `CSignalScorer` and `CCompositeDirectionEngine` both require the execution-timeframe regime to be tradeable. The regime engine's `TradingAllowed()` predicate excludes `AX_REGIME_UNSAFE`; its aggression multiplier reduces exposure in other classified states, including chaotic conditions.

The separate adaptive market-regime posture is observational in the inspected path. It does not independently veto entries. If the intended policy is to hard-block additional states such as CHAOTIC, that is a strategy-policy change and requires explicit approval plus replay evidence. No such change was made.

## 7. Dashboard correction

The dashboard's `extendedEnginesIntegrated` description previously claimed composite direction, eligibility and lifecycle were not wired into the live tick path. That statement contradicted the actual calls in `AxAttemptEntry`.

The source flag is now true, and the dashboard comment now defines it as **source integration only**, not native compile, Strategy Tester or broker validation.

## 8. Remaining verification

1. The recursive local include graph is now generated by the repository script and guarded by a source-contract test.
2. The key entry decision path is source-traced. A new companion analyzer, `scripts/analyze_flipdemon_call_graph.py`, now extracts function definitions across the EA and recursively included local headers and emits name-resolved call edges. The source-contract tests check that the `AxAttemptEntry` helper edges include the foreign-position, exposure-count and HTF-confluence checks.
3. The helper graph is deliberately conservative, not a complete semantic MQL5 call graph. It retains overload candidates and discloses unresolved class ownership/receiver types, virtual dispatch, function pointers, macros, templates and runtime branch execution. Review the candidate edges against source before treating any one edge as authoritative.
4. Native MetaEditor compilation remains outstanding.
5. Controlled MT5 Strategy Tester runs remain outstanding.
6. Multi-position restart, partial-close, campaign recovery and throughput require controlled runtime evidence.
7. The adaptive market-regime model remains observational until a separately reviewed permission policy is defined and tested.

No profitability or live-broker performance claim is made by this audit.

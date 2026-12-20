# Institutional Governance Input Provenance Audit

**Branch:** `claude/autopsy-flipdemon-extreme-l4ei3d`  
**Audit basis:** source inspection of the EA entry funnel, live engine instances, and the 15-gate permission matrix.  
**Status:** design and provenance audit only. No trading authority was changed.

## Decision

Do not connect `CTradePermissionMatrix` to `AxAttemptEntry()` yet. The matrix requires 15 inputs, but the current EA does not expose a complete, semantically equivalent set of live engine outputs. Filling missing fields with constants, inferred scores, or duplicate calculations would create false permission evidence.

The existing entry funnel remains authoritative: emergency controls, recovery and persistence checks, `CRiskEngine::PreTradeAllowed()`, session and anti-chop controls, VWAP direction, composite direction, HTF confluence, sizing, account-risk checks, and execution preflight.

## Gate-by-gate provenance

| Matrix input / gate | Existing source inspected | Assessment |
|---|---|---|
| Data integrity | Trade journal persistence, recovery readiness, virtual-exit registry persistence, account-risk integrity lock in `AxAttemptEntry()` | Real hard prerequisites exist, but they are distributed checks, not yet one timestamped governance snapshot. |
| Crisis / black swan | `CNewsDefenseEngine` exposes availability, blocked state, and event state | News calendar protection is not a validated black-swan severity classifier. Do not equate the two. |
| Drawdown halt | `CRiskEngine` exposes daily and weekly loss limits and kill state; adaptive flip sizing exists | A complete, canonical drawdown-state mapping for the matrix has not been established. |
| Consecutive-loss breach | `CRiskEngine::ConsecutiveLossLimitBreached()` | Directly available from the live risk authority. |
| Execution-failure breach | `CRiskEngine::ExecutionFailureLimitBreached()`; execution anomaly monitor is observational | Direct risk-engine circuit breaker is available. The anomaly monitor's quarantine remains diagnostic and must not be silently promoted to a trading gate. |
| Volatility shock | Live `CRegimeEngine` provides ATR, volatility ratio, regime and `TradingAllowed()`; separate volatility engine is not confirmed as live authority | No validated mapping from live regime outputs to the matrix's `ENUM_AX_VOLATILITY_STATE`. |
| Composite direction | `CCompositeDirectionEngine` is instantiated and evaluated in `AxAttemptEntry()` | Live directional result exists and is already enforced against the requested side. |
| Execution eligibility | Existing `CExecutionEligibility` class is present, but the inspected entry funnel does not call it | Not a live source. Do not set this input true merely because other preflight checks pass. |
| Liquidity score | Live `CLiquidityEngine` supplies attack readiness and directional score components to the signal scorer | A standalone calibrated 0..100 governance liquidity-quality score is not established. |
| Execution-cost score | Live `CSpreadCostIntelligence::Assess()` evaluates spread, ATR, target, lot size, tick economics and slippage evidence | Assessment is available, but no approved mapping to the matrix's 0..100 score exists. |
| Price-impact score | Order-book / impact-cost sizing logic exists in the EA | A complete normalized score with explicit unavailable-data semantics is not established. |
| Alpha score | `SAxScore` provides buy/sell scores, confidence and score gap | Existing signal confidence is not automatically a validated alpha-quality measure. Calibration and provenance are required. |
| Capacity score | No live capacity engine output identified in the inspected entry path | Missing. |
| Crowding proxy score | No live crowding proxy output identified in the inspected entry path | Missing. |
| Hidden-risk score | No live hidden-risk detector output identified in the inspected entry path | Missing. |

## Integration rules

1. Each input must carry source identity, observation timestamp, validity, and the exact engine result used.
2. Missing, stale, non-finite, or semantically incompatible observations must fail closed. They must never be replaced with a permissive default.
3. Do not create a second regime, liquidity, alpha, execution-cost, or risk calculator merely to satisfy the matrix interface.
4. Preserve the existing `CRiskEngine` hard veto. The matrix may add restrictions; it must never weaken or bypass current controls.
5. Keep `ANALYSIS_ONLY` as the default. The matrix must be tested independently before any entry-path integration.
6. The native MQL5 harness must be run in MetaEditor/MT5 before claiming runtime validation. Python source-contract tests are not a substitute for native execution.

## Recommended implementation order

1. Define a provenance-bearing governance snapshot that accepts already-computed engine outputs only.
2. Wire only fields with exact semantic matches and explicit validity checks.
3. Implement or formally defer the missing capacity, crowding, hidden-risk, crisis-severity and execution-eligibility sources. Do not invent their values.
4. Add a shadow evaluation path that logs matrix verdicts beside the existing entry decision without changing permission.
5. Compare shadow verdicts against existing risk vetoes and known scenarios. Resolve disagreements before enabling the matrix as an additional veto.
6. Only then add the matrix verdict as a restrictive final gate in `AxAttemptEntry()`, with native regression tests.

## Verification boundary

The source-level CI run #1354 passed on commit `82cbdd77a4fe0571f39e52ffabd6f25b0d5b98fa`. That confirms the repository's configured automated checks for that commit. It does not establish native MetaEditor compilation, MT5 harness execution, Strategy Tester behaviour, or broker execution performance.

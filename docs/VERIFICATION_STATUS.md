# Verification Status

**Last updated:** 2026-12-29  
**Reviewed branch:** `claude/autopsy-flipdemon-extreme-l4ei3d`  
**Reviewed source head:** `ec1a2f7a6ffbfdad0518166c5ce6dbe527a6c716`

This page separates repository-level evidence from execution inside MetaTrader 5. A passing source test is not a native compile or broker test.

## Current verification

| Verification layer | Status | Evidence |
|---|---|---|
| Structural-momentum source integration | PASS on `e4ca23c` | GitHub Actions run #3422 passed: 8/8 structural-momentum tests and 641/641 MQL5 source-hygiene tests. |
| Latest grid-recovery and survival-comment changes | PENDING | Commits after #3422 changed recovery-volume normalization, added a source-contract test, and corrected stale documentation. A workflow result for source head `ec1a2f7` has not been verified. |
| Native MetaEditor compilation | NOT VERIFIED | No native compiler result is available. Zero errors and warnings are not established. |
| MT5 Strategy Tester | NOT VERIFIED | No end-to-end Strategy Tester report is available. |
| Broker demo forward testing | NOT VERIFIED | No broker demo evidence is available. |
| Live validation | NOT VERIFIED | No live-money validation is claimed. |

## Confirmed source findings

1. **Grid recovery sizing defect corrected:** the proposal model previously clipped a required recovery volume to a smaller approved ceiling and could still return a valid proposal even when that volume could not cover the modeled deficit. It now rejects requirements above approved capacity, normalizes upward from the broker's minimum-volume anchor, and rejects a result that cannot cover the modeled deficit without exceeding the supplied ceilings.
2. **Grid/martingale remains proposal-only:** `GridMartingaleIntelligence.mqh` is not included by the live EA. It requires an externally persisted full-sequence reservation and an independently ready Anti-Blow authority. Those are not supplied by the current live execution path. Do not describe grid/martingale execution as implemented.
3. **Survival-capacity documentation corrected:** the collector has a monetary concentration-stress path. Execution stress is bound separately to the exact final candidate volume and account currency. Unknown or stale inputs must continue to block new LIVE exposure.
4. **Structural momentum remains confirmation-only:** the three signal concepts do not own order submission or create a direction from a neutral base signal. Their independent timeframe wiring passed the cited source checks.

## Open engineering gates

1. **Execution evidence:** calculate and persist slippage against each broker-confirmed deal, extend durable calibration across every configured symbol, cover the synchronous chart route, and test restart replay.
2. **Symbol calibration:** use durable symbol-keyed observations from confirmed, benchmarked fills. Never transfer chart-symbol observations to an off-chart instrument.
3. **Survival intelligence:** validate account-wide monetary execution-stress and concentration valuation across positions, pending orders, reservations, and proposed exposure. Verify that the exact candidate-volume reserve is remeasured immediately before reservation.
4. **Campaign lifecycle:** prove independent multi-symbol operation on both hedging and netting accounts, including partial fills, netting reversals, close events, and restart recovery.
5. **Grid/martingale integration:** connect the proposal model to the existing Account Flip growth and campaign pipeline only after a durable full-sequence journal, Anti-Blow authority, complete adverse-loss and margin producers, and crash/restart reconciliation are present. The model must not submit orders or bypass Hybrid Lot Size Intelligence.
6. **Native validation:** compile in MetaEditor with zero errors and warnings, run MT5 Strategy Tester scenarios, then complete broker demo forward tests.

## Policy constraints retained

- Keep `ANALYSIS_ONLY` as the default.
- Do not introduce a fixed 2% risk ceiling or arbitrary position-count restriction.
- Keep adaptive lot sizing tied to measured monetary exposure and verified capacity.
- Do not add discretionary break-even, trailing-stop, or partial-profit exit behavior.
- Preserve broker-confirmed partial-fill accounting and exact campaign/position ownership.
- Protective management and exits for existing exposure must remain available when fresh entries are locked.
- A queued asynchronous request is not a confirmed fill. A confirmed deal is not proof that the intended protective stop is retained.
- Do not claim profitability, production readiness, or live safety from static CI.

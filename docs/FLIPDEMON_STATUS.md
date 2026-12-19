# AUTOPSY X / FlipDemon Extreme: engineering status

**Updated:** 2026-12-19  
**Branch:** `claude/autopsy-flipdemon-extreme-l4ei3d`  
**Reviewed source head:** `2980e5807d5add1cde42b8035b71a8deb371ae67`  
**Pull request:** [#51](https://github.com/davidwillie998-droid/Autopsy-X-/pull/51)

This document separates code that exists from behavior that has been verified in the MT5 runtime. A source implementation is not proof of broker execution, restart recovery, or profitability.

## Six coordinated workstreams

| Workstream | Source evidence found | Remaining closure evidence | Status |
|---|---|---|---|
| 1. Execution evidence | `OrderSendAsync()`, request IDs, campaign-intent registry, deal-fill journal and transaction reconciliation exist. | Persist the exact executable bid/ask, point size and quote timestamp before dispatch. Bind that benchmark to the request, broker order and every deal. Recover the chain after restart. Callback-time quotes are not valid substitutes. | PARTIAL |
| 2. Symbol-specific calibration | Execution stress estimator and execution-quality journal exist. | No complete durable portfolio calibration registry keyed by broker symbol and evidence quality was established. Off-chart symbols must not borrow chart-symbol observations. | INCOMPLETE |
| 3. Survival intelligence | Adaptive survival capacity, reservation-aware monetary evaluation, account risk scanning, and chart-symbol execution-stress gating are present. | Prove complete account-wide monetary valuation of open positions, pending orders, reservations, concentration and execution stress. Missing or stale inputs must fail closed for new exposure. | PARTIAL |
| 4. Multi-symbol campaign lifecycle | Multi-symbol campaign-intent registry, position-state registry, hedging managers, netting-add path, async dispatch and restart-recovery components exist. Netting reversal uncertainty is quarantined. | Demonstrate independent simultaneous campaigns, exact identifier ownership, hedging-leg recovery, netting aggregation, partial broker-fill accounting, close/reversal reconciliation and restart recovery under broker events. | PARTIAL |
| 5. Strategy decision-path verification | Multiple research and strategy modules are present in the source tree and some feed composite gates. | Audit every claimed strategy/intelligence module from data acquisition through signal qualification, sizing, entry, management and exit. A header or dashboard flag alone is not integration evidence. | INCOMPLETE |
| 6. Native validation | Static source-safety workflow has passed at commit `2980e5807d5add1cde42b8035b71a8deb371ae67` (run #2898). | Native MetaEditor compile with zero errors/warnings, MT5 Strategy Tester runs, then demo forward tests covering fills, rejections, requotes, latency, hedging, netting and restart. | NOT VERIFIED |

## Confirmed policy checks

- The main EA declares `#property strict`.
- The inspected main EA source has no direct calls matching `PositionClosePartial()`, `CombinedBreakEven()` or `TrailingStop`. This is a source-text check, not proof that every indirect stop-management path obeys the policy.
- Adaptive monetary sizing and opportunity allocation are present. No new fixed 2% ceiling or arbitrary position-count cap is introduced by this status update.
- Broker-confirmed partial fills must continue to be reconciled. That accounting is distinct from discretionary partial-profit exits, which remain outside the strategy policy.
- `ANALYSIS_ONLY` remains the required default and live execution remains gated pending validation.

## CI and merge state

- Static safety workflow run #2898 passed for commit `2980e5807d5add1cde42b8035b71a8deb371ae67`.
- An earlier run #2894 failed. The later passing run does not erase that history; the relevant run logs should be inspected if the failure is material to a later change.
- PR #51 remains the established continuation. Do not create a replacement branch or blindly resolve its existing merge conflicts.
- Static CI does not compile MQL5 and does not establish broker-runtime correctness.

## Engineering order

The six workstreams are coupled. Execution benchmarks feed calibration; calibration feeds execution-stress valuation; stress valuation feeds survival capacity and adaptive lot sizing; campaign ownership and reconciliation make those valuations durable; strategy verification establishes what is allowed to request exposure; native MT5 validation tests the integrated lifecycle.

No workstream should be marked complete solely because its class, header, journal or static test exists.

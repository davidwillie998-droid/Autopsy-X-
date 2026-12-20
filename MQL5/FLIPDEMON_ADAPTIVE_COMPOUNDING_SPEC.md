# FlipDemon Extreme HFT: Adaptive Opportunity Sizing

**Current authority, 13 December 2026.** This specification replaces all earlier versions that imposed a universal 2% per-entry or account-wide risk ceiling, fixed gross-lot/directional-lot limits, or arbitrary position-count limits.

## Objective

Size each opportunity from its actual quality and current market conditions. The EA must not enforce a universal percentage ceiling, a fixed gross-lot ceiling, a directional-lot ceiling or a strategy position-count ceiling. Broker contract limits, valid stops, margin availability, execution integrity and recoverable position state remain mandatory.

Execution default remains `AX_EXEC_ANALYSIS_ONLY`. This document is a design requirement, not proof that adaptive sizing or multi-ticket execution is complete.

## Sizing requirements

1. Validate equity, symbol contract metadata, quote freshness, entry price, direction and the initial protective stop.
2. Calculate the monetary loss for one lot from entry to stop using broker-aware `OrderCalcProfit`.
3. Derive a baseline volume from the current account state and the opportunity-sizing model.
4. Adjust volume using calibrated opportunity evidence, including signal quality, regime, trend alignment, order flow when available, liquidity, volatility, execution costs and the EA's verified historical outcomes.
5. Do not treat a score as a calibrated 100% win probability. Record the evidence and the exact sizing inputs for every decision.
6. Normalize volume to the broker's current minimum, maximum and step. Never round a sub-minimum calculated volume upward.
7. Calculate actual margin for the final proposed volume. Reject only when the broker cannot accept the volume, required margin is unavailable, the protective stop is invalid, or execution/account state cannot be verified.
8. Reconcile broker-confirmed positions, pending orders, fills and reservations. This is exposure observation and execution integrity, not a fixed percentage account-risk ceiling.

## Campaign continuation

- No fixed campaign-entry or position-count ceiling.
- Additions require a fresh, deduplicated continuation signal.
- Add only to a valid, profitable campaign. Never average down or use martingale sizing.
- Every live position and pending order must have known identity, actual volume, protective stop and broker state.
- On netting accounts, reconcile the broker's aggregate position against deal-level campaign attribution.
- On hedging accounts, each ticket requires independent management and restart recovery before execution can be enabled.
- If campaign attribution, stop state or broker exposure is unknown, block new additions until reconciliation succeeds.

## Exit requirements

- No partial profit-taking or scale-out.
- No automatic break-even stop movement.
- No trailing stop.
- No fixed maximum holding-time exit.
- Keep the original protective stop verified after entry.
- Close the entire managed position when the thesis is invalidated, structure breaks, reversal is confirmed, or the full campaign exit condition fires. Do not close solely because a timer expired.
- Manual close remains available.
- Broker partial fills are execution events, not scale-out decisions. Account for their actual deal volumes and costs.

## Current implementation boundary

The fixed 2% clamp, distributed 2% aggregate ceiling, EA gross-lot/directional-lot caps, and configurable position-count gates have been removed in the active change branch. Automatic partial-close, break-even and trailing-stop execution paths have also been deleted.

The base lot calculation is still percentage-derived. Opportunity-adaptive sizing is not yet complete. The old maximum-hold timer exit has been removed; the projected hold duration remains only in the swap-cost estimate. The EA still owns one runtime position state and one chart-symbol management path, so removing count gates does not create a safe multi-ticket controller. A durable per-ticket/campaign manager, netting aggregation, hedging lifecycle, deal attribution and restart recovery remain required before independent multiple-position execution is enabled.

## Validation requirements

- Static audit proves no universal 2% clamp, aggregate ceiling, gross-lot cap, directional-lot cap, arbitrary position-count gate, partial-close method, break-even method or trailing-stop method remains in the live source path.
- Automated tests cover adaptive sizing inputs, broker volume normalization, margin calculation, opportunity scoring, campaign attribution, duplicate-signal rejection, deal reconciliation and restart recovery.
- Native MetaEditor compilation and controlled MT5 Strategy Tester runs are separate requirements.
- Demo execution, broker-specific behaviour and live performance must never be inferred from static tests.

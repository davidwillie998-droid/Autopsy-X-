# FlipDemon Extreme: Adaptive Campaign Pyramiding

Status: implementation contract. This document defines the requested behaviour; it does not claim that the multi-ticket controller or adaptive sizing is complete.

## Objective

Scale into verified continuation opportunities without a fixed strategy position-count ceiling, gross-lot ceiling, or universal percentage risk ceiling. Order count and lot size are determined by opportunity quality, broker contract limits, available margin, execution quality and the integrity of campaign state.

## Sizing policy

- No universal 2% per-entry ceiling.
- No fixed account-wide percentage stop-risk ceiling.
- No arbitrary maximum number of positions, entries or campaign additions.
- No EA-imposed gross-lot or directional-lot ceiling.
- Lot sizing must respond to opportunity quality, current equity, stop distance, actual contract value, execution costs, liquidity and available margin.
- Broker minimum/maximum volume, volume step, margin availability, protective-stop validity and server execution rules remain mandatory. These are real trading constraints, not strategy caps.
- A strong signal score is not a proven 100% win probability. Opportunity sizing must use calibrated evidence and record the inputs behind every decision.
- Never average down, martingale, promote a sub-minimum lot upward, or widen a protective stop to rescue a losing trade.

## Campaign continuation

Additions are permitted only after the campaign controller can prove:
- The current campaign remains profitable after commission, swap and known execution costs.
- The original thesis, structure and directional regime remain valid.
- A fresh continuation signal has not already been consumed.
- Momentum has resumed in the campaign direction.
- Every live broker position and pending order has known identity, volume, stop and current status.
- The proposed order passes broker margin, contract, stop-distance, spread, liquidity and execution checks.

No arbitrary addition counter is used. Duplicate signals, stale data, unknown position state, unprotected exposure or failed reconciliation are rejected.

## Whole-position exit policy

- No partial profit-taking or scale-out.
- No automatic break-even stop movement.
- No trailing stop.
- No fixed maximum holding-time exit.
- Keep the original protective stop verified at entry.
- Exit the full managed position when the thesis is invalidated, structure breaks, reversal is confirmed, or the campaign's full-exit condition fires. Never close solely because a timer expired.
- Manual close remains available.

Broker partial fills are not partial profit-taking. They are execution events and must be reconciled using actual filled volume and deal history.

## Position lifecycle requirement

The current EA still has one runtime position state (`g_posState`) and one chart-symbol management path. The arbitrary position-count inputs and risk-engine count gates have been removed, but that does not magically create multi-ticket support. A durable per-ticket/campaign controller, restart recovery, deal attribution, netting aggregation and hedging-ticket tests are still required before multiple independent positions or campaign additions can be enabled safely.

## Validation

- Static source audit must prove the old 2% clamps, lot ceilings, position-count gates, break-even, trailing and partial-close execution paths are absent.
- Python and server tests must cover adaptive sizing inputs, broker-valid volume, actual margin, campaign identity, deal reconciliation, restart recovery and full-position exits.
- Native MetaEditor compilation and controlled MT5 Strategy Tester runs remain separate requirements.
- No CI, compile, tester or live-performance claim may be made without the corresponding evidence.

# Risk Sizing Policy Audit

**Status:** Superseded on 13 December 2026.

The former audit certified a fixed 2% per-entry clamp. That rule is retired and must not be restored.

## Current source policy

- `CRiskEngine::Configure()` accepts a validated positive sizing percentage without a universal 2% clamp.
- `CAccountRiskCalculator` observes broker-confirmed positions and pending orders, calculates monetary stop exposure, and reports reconciliation state without applying a fixed aggregate percentage ceiling.
- The distributed risk ledger serializes reservations and reconciles broker snapshots without rejecting reservations solely because they cross a 2% account-risk threshold.
- EA-imposed gross-lot, directional-lot and open-position-count caps have been removed from the live risk admission path.
- Broker volume constraints, valid protective stops, margin availability, fresh quotes, execution quality, broker snapshot integrity and durable journal state remain required.

## Important implementation boundary

Removing fixed ceilings does not complete opportunity-adaptive sizing. The current base lot calculation remains percentage-derived, and the EA still has a single runtime position state. A multi-ticket campaign controller and restart-safe position attribution must be completed before independent multi-position execution is enabled.

## Exit policy

The live EA no longer contains break-even, trailing-stop or partial-close execution methods. It keeps the original protective stop and exits the full managed position through the thesis/structure exit path or manual operator action.

## Verification boundary

Static source checks and automated tests are not MetaEditor compilation, MT5 Strategy Tester evidence, broker demo validation or proof of profitability. Each must be reported separately when actually run.

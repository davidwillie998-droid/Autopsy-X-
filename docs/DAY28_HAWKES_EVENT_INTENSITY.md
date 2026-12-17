# Day 28: Hawkes Event Intensity

## Status and scope

This is a research-only, observational component. It estimates signed quote-event intensity from the accepted MT5 market-data stream. The event direction is inferred from mid-price movement; it is not exchange aggressor-side volume, a consolidated tape, or a full order-book event feed.

The current EA integration observes the chart symbol's `CMarketData` stream. It is not yet an independently calibrated per-symbol Hawkes registry for every symbol in the portfolio. Each instrument requires its own event thresholds, parameters, session treatment and validation.

## Model

For signed event types buy/up and sell/down, the conditional intensities are

`lambda_buy = mu_buy + alpha_BB * buy_state + alpha_BS * sell_state`

`lambda_sell = mu_sell + alpha_SB * buy_state + alpha_SS * sell_state`

Both states decay exponentially between accepted observations at common rate beta. An up or down event increments its corresponding state by one.

The implementation enforces a conservative sufficient stability bound: the maximum row sum of the non-negative excitation matrix divided by beta must be below 0.95. This is stricter than the theoretical subcritical boundary of one. It is a defensive calibration constraint, not a fitted estimate.

## Data contract

- Input: accepted `SAxTick` samples, timestamp in milliseconds, monotonic sequence, mid price and direction.
- Duplicate or out-of-order sequence numbers are ignored or invalidate the observation state.
- A timestamp regression clears event state and requires a fresh baseline.
- Optional minimum-move threshold classifies direction from displacement relative to the last classified event reference.
- Warm-up requires the configured minimum number of classified events.
- Snapshot age is checked by `Evaluate(nowMsc, out)`; stale observations are marked invalid.
- The module does not persist calibrated parameters or event history across terminal restarts.

## Integration boundary

The EA updates the observer after `CMarketData::OnTickUpdate()` accepts the chart-symbol sample. The snapshot is telemetry only. It is not wired to Scan, Score, Attack, Manage, Flip, Exit, sizing, stops, order submission, or execution permission.

No partial exits, trailing stops, break-even rules, fixed 2% ceiling, or arbitrary position-count restriction are introduced.

## Calibration and validation

Do not use illustrative constructor defaults as market calibration. Estimate parameters on chronological training data, account for session-dependent baseline intensity, and test on untouched periods. Check residual time-rescaling, parameter stability, and forecast improvement against Poisson and empirical-rate baselines.

The Python reference tests in `tests/test_hawkes_event_intensity.py` check the mathematical intensity, likelihood expression, stationarity input constraints, and static EA integration boundary. They do not compile or execute the MQL5 class.

## Known limitations

1. Chart-symbol only, not portfolio-wide multi-symbol event ownership.
2. Common decay rate across both event types.
3. No seasonal baseline function, marked events, or multivariate cross-symbol excitation.
4. No durable event journal or fitted-parameter store.
5. Quote-direction inference is not trade aggressor classification.
6. Native MetaEditor compilation, MT5 tick replay, broker-specific calibration and forward validation remain required.

## References

- Hawkes, A. G. (1971), Spectra of some self-exciting and mutually exciting point processes, Biometrika 58(1), 83-90.
- Ogata, Y. (1981), On Lewis' simulation method for point processes, IEEE Transactions on Information Theory 27(1), 23-31.
- Chavez-Demoulin, V. and McGill, J. (2012), High-frequency financial data modeling using Hawkes processes.

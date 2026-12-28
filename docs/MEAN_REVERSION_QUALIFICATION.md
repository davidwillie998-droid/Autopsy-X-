# AUTOPSY X mean-reversion qualification

## Scope

`MeanReversionQualification.mqh` is a statistical evidence filter layered on the existing `OrnsteinUhlenbeckResearch.mqh` estimator. It does not create a second price model and does not submit orders, size positions, modify campaigns, or grant execution permission.

## Qualification contract

A candidate is rejected unless all of the following hold:

1. The caller classifies the market as `AX_REGIME_RANGE` or `AX_REGIME_MEAN_REVERSION`.
2. The existing OU estimator reports `AX_OU_MEAN_REVERTING`.
3. The AR(1) coefficient remains strictly between zero and one.
4. Fit quality and chronological beta stability satisfy configured thresholds.
5. The OU half-life falls within a configurable bar window.
6. The residual z-score is within a bounded opportunity interval.
7. Estimated round-trip costs, expressed in residual standard deviations, are deducted before the minimum net edge test.
8. The source completed bar is present and fresh.

A positive residual z-score maps to a short residual trade; a negative score maps to a long residual trade. This is a direction proposal for the later strategy arbiter, not a trade instruction.

## Initial defaults

The initial values (1.5 minimum absolute z-score, 4.0 maximum absolute z-score, 0.5 minimum net edge in z units, 1 to 48 bars half-life, 0.20 minimum R-squared, 0.20 maximum split-window beta drift, and 180 seconds maximum source age) are conservative engineering defaults for testability, not empirically optimized parameters. They must be calibrated per symbol and timeframe using walk-forward tests. Do not assume the same thresholds transfer between FX, metals, crypto, and synthetic indices.

## Research limitations

An accepted AR(1) fit is not proof of true stationarity or future convergence. The existing OU estimator uses a rolling regression and split-window stability check; it does not by itself establish cointegration, rule out structural breaks, or prove that a residual is economically tradable. For pairs trading, the residual must come from a separately validated hedge ratio and synchronized price series. For single-instrument mean reversion, the equilibrium definition must be justified and frozen point-in-time.

Before any execution wiring, add:
- unit tests against deterministic stationary and non-stationary synthetic series;
- walk-forward stability and parameter-sensitivity analysis;
- spread, commission, swap/funding and slippage modelling;
- multiple-testing correction and deflated Sharpe evaluation;
- regime-transition and stale-data replay tests;
- broker-demo validation.

The module is intentionally not included in the live entry pipeline yet. Existing trend-following authority and the global confirmation gate remain unchanged.

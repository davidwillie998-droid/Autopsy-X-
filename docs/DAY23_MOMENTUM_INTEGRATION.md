# Day 23 EA Integration: Multi-Horizon Time-Series Momentum

## Scope

Adds a symbol-owned, completed-bar time-series momentum estimator to
`CMultiSymbolTrendContext`. It is separate from the existing tick-level
`CMomentumEngine`, which measures tick velocity, acceleration, displacement,
persistence and exhaustion.

## Model

For each symbol and configured regime timeframe, cumulative log returns are
measured over 5, 20 and 60 completed bars:

`R_L(t) = log(C[t-1] / C[t-1-L])`

Each horizon is normalized by the standard deviation of the latest 60
completed one-bar log returns multiplied by `sqrt(L)`:

`Z_L(t) = R_L(t) / (sigma_60(t) * sqrt(L))`

A directional candidate is eligible only when at least two horizons have
normalized momentum at or above +0.20 (BUY), or at or below -0.20 (SELL).
Otherwise there is no directional consensus.

Momentum decay is recorded as `abs(Z_5) - abs(Z_60)`. It is diagnostic,
not a separate entry trigger.

## Data and isolation

- CopyClose starts at shift 1. The forming bar is excluded.
- Each estimator is bound to one broker symbol and one timeframe.
- Each symbol estimates its own return volatility and momentum readings.
- 61 completed closes are required. Missing history, invalid closes, or zero
  volatility make the estimator unavailable and block directional approval.
- No cross-symbol parameter fitting or distribution transfer is performed.

## Decision boundary

The model is an additional directional confirmation in
`CMultiSymbolTrendContext::SignalAllowsDirection`. Existing tick momentum,
microstructure, liquidity, regime, W1/D1/H4, AlphaTrend, MFI, Slingshot and
precision-entry checks remain in place.

It does not submit orders, change sizing, alter stop/exit behaviour, change
execution permissions, or enable live trading. The existing ANALYSIS_ONLY
default is preserved.

## Explicitly not included

Cross-sectional relative-momentum ranking is not wired in this change. The EA needs a
synchronized, point-in-time universe ranking contract before relative ranks can be
used to influence candidate selection. A per-symbol absolute-momentum signal is not
misrepresented as cross-sectional momentum.

## Validation still required

1. Native MetaEditor compile with zero errors and warnings.
2. Reference tests for 5/20/60 horizon calculations, neutral consensus,
   two-of-three agreement, invalid data and bar-shift handling.
3. Chronological, instrument-separated replay for XAUUSD, GBPJPY and each
   Deriv synthetic instrument. Calibrate thresholds independently.
4. Compare the existing baseline with the added confirmation using net
   expectancy after spread, commission and slippage, turnover, drawdown,
   missed-trade rate and out-of-sample stability.
5. MT5 Strategy Tester and demo-forward validation before any execution-mode
   change. No such change is included here.

Synthetic model definitions are not empirical market evidence. This
integration does not claim improved accuracy or profitability.

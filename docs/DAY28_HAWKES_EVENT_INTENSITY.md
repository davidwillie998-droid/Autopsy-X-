# Day 28: Hawkes Event Intensity in AUTOPSY X

## Status and scope

The existing CHawkesEventIntensityEngine is retained and completed with explicit EA inputs and a per-symbol/session CSV diagnostics journal. It is research-only. Its outputs do not authorize entries, exits, campaign reversals, position sizing, partial closes, or order routing.

The live EA currently feeds this estimator from the chart symbol's accepted CMarketData tick stream. This is not yet a portfolio-wide per-symbol estimator. Multi-symbol event streams require independent tick subscriptions and per-symbol state before that claim can be made.

## Model

The engine maintains two exponentially decaying event states, inferred upward and downward quote-price changes. The intensity equations are:

- lambda_buy = mu_buy + alpha_BB * buy_state + alpha_BS * sell_state
- lambda_sell = mu_sell + alpha_SB * buy_state + alpha_SS * sell_state

Between observations, each state decays by exp(-beta * elapsed_seconds). A classified event increments its corresponding state by one.

The implementation applies a conservative sufficient stability check: each row sum of the non-negative excitation matrix divided by beta must be below 0.95. This is stricter than the theoretical spectral-radius condition and is intended to reject obviously unstable configurations, not to estimate stability from market data.

## Inputs

The EA exposes background intensities, four excitation coefficients, decay rate, minimum classified event count, stale-age limit, and optional minimum move threshold. Defaults preserve the estimator's prior constructor values. These are provisional starting values, not fitted market parameters.

- Intensities and excitation coefficients are in events per second.
- beta is inverse seconds.
- Tick displacement threshold is in symbol points.
- The engine's directional events are inferred from accepted mid-price tick movement. They are not exchange aggressor-side trades, order-book events, or a consolidated tape.

## Journal

The journal writes MQL5/Files/AutopsyX_Hawkes_<symbol>_<session>.csv. It records timestamp, event count, buy/sell intensity, normalized imbalance, clustering contribution, acceleration, sample confidence, status, and validity. Rows are flushed every 64 writes and on deinitialization. File errors are logged and do not change trading permissions.

## Validation

Run python -m unittest tests.test_hawkes_event_intensity -v from the repository root. The tests independently check exponential decay, branching ratio, likelihood finiteness, event chronology validation, source wiring, and absence of trade APIs in the research components.

Outstanding validation:
- Native MetaEditor compile with zero errors and warnings.
- MQL5 runtime comparison against the independent Python reference.
- Replay with real broker tick history and time-of-day seasonality controls.
- Out-of-sample residual and forecast evaluation.
- Separate per-symbol estimator instances for the configured portfolio universe.
- Broker-specific calibration. Do not reuse coefficients across XAUUSD, FX, metals, or Deriv synthetic instruments without evidence.

## Operational boundary

The estimator consumes accepted chart-symbol ticks and writes diagnostics only. A stale or invalid estimator state is not a trading veto or trade trigger. No live order, lot-size, stop, exit, campaign, or execution-permission logic is connected.

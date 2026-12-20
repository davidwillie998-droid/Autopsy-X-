# MT5 Snapshot Export and Replay Gate

## Snapshot export

The EA's optional `InpEnableMarketSnapshots` input enables a buffered CSV recorder.
It captures every valid tick accepted by the EA's market-data layer before downstream
integrity/risk gates can return early. When that tick reaches score evaluation, the
recorder attaches the same-tick blended BUY/SELL score, confidence, action and regime.
Rows also carry engine/pending/position state, account equity and margin fields, and
the symbol's execution/volume specifications. The `score_updated` field distinguishes
a same-tick decision from a raw tick that was rejected before scoring.

Schema version 2 also exports the regime-classifier availability flag, its
classification timestamp, regime class and confidence, plus SuperTrend
availability, direction, value, multiplier and closed-bar timestamp. These
fields allow a paired regime ablation to reject stale or unavailable trend
observations instead of silently treating them as neutral. Schema version 2
does not change the legacy score or execution fields.

The recorder is observational only. It does not grant execution authority, change
risk calculations, or participate in entry eligibility. Rows are buffered in memory
and flushed by `OnTimer`, outside the tick handler. The buffer holds 4,096 rows;
overflow is counted in `dropped_before` on the next accepted tick and in a final
`SUMMARY` footer, including drops after the last accepted tick. Any nonzero dropped
count makes a file ineligible for replay import.

Files are written under the terminal's `MQL5/Files` directory with a unique
recording-session timestamp in the filename. They are not written to the Common
Files directory.

## Snapshot integrity preflight

Run from the `intel` package environment:

```bash
python -m autopsyx.mt5_snapshot MQL5/Files/AutopsyX_MarketSnapshots_<symbol>_<magic>_<session>.csv
```

The validator checks required schema, numeric integrity, symbol/magic consistency,
quote validity, timestamp regressions, sequence gaps and recorder-reported drops.
Equal-millisecond timestamps are reported but allowed because multiple valid ticks
can share the same millisecond timestamp.

A passing validator means only that the CSV is structurally eligible for import.
It does not mean the strategy was replayed, compiled, or profitable.

## Regime/SuperTrend evidence audit

Run from the `intel` package environment:

```bash
python -m autopsyx.mt5_regime_evidence MQL5/Files/AutopsyX_MarketSnapshots_<symbol>_<magic>_<session>.csv
```

This schema-v2-only report performs the snapshot integrity preflight, then
deduplicates scored observations by closed-bar classification timestamp. It
reports classifier/SuperTrend availability, timestamp freshness, directional
alignment and conflict rates, and non-directional regime coverage. A file must
contain one symbol and pass the existing no-drop/no-gap integrity gate.

The current export does not contain a counterfactual regime classification
with SuperTrend disabled, forward-return labels, or trade-outcome attribution.
The report is therefore a descriptive evidence audit, not a true performance
ablation and not a prediction-quality estimate. Do not use its alignment rate
as evidence of profitability or improved trade expectancy.

## Actual EA replay and performance claims

The Python validator does not execute MQL5. Actual strategy replay must run the
compiled Expert Advisor in MT5 Strategy Tester using broker-quality historical
ticks or a separately verified custom-symbol tick import. The test report must
identify the symbol, broker/server, date range, tick model, spread/commission/
slippage assumptions, terminal build, EA commit and tester report artifact.

No historical performance claim is permitted until that actual MT5 run exists.


## Spread-aware forward-outcome comparison

A research-only forward-outcome evaluator is available:

```bash
python -m autopsyx.mt5_regime_ablation MQL5/Files/AutopsyX_MarketSnapshots_<symbol>_<magic>_<session>.csv --horizon-ms 60000 --max-label-lag-ms 5000 --minimum-samples 30
```

It compares the baseline directional regime classification against a stricter
subset that only retains observations where a fresh SuperTrend direction agrees
with the regime direction. It uses the first available quote at or after the
requested horizon. Long outcomes enter at ask and exit at bid; short outcomes
enter at bid and exit at ask, so the observed round-trip spread is included.

The report separates development (first 60%), validation (next 20%) and holdout
(final 20%) chronologically. A forward label that crosses its split's final
decision timestamp is discarded. The minimum-sample threshold marks small
groups ineligible rather than presenting unstable metrics as evidence.

This is not a complete trading backtest. Commission, slippage, latency, fill
probability, position sizing, overlapping exposure and portfolio constraints
are not modelled. The enhanced subset is conditional on SuperTrend agreement,
not a counterfactual rerun of the EA with SuperTrend disabled. Treat the report
as a quote-level research diagnostic only. Evaluate each instrument separately.

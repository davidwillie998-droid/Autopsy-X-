# AUTOPSY X Overnight Drift Research Protocol

## Status and scope

This is an offline research programme, not a live trading feature. The
research harness is in `python/autopsy_research/overnight_drift.py`; it is
not imported by MQL5 and cannot submit orders. No profitability claim is made.

The baseline is the social-media rule supplied for investigation:
enter long at 17:05 Central Time and exit at 03:00 Central Time. The
baseline is not assumed to be profitable or equivalent to the New York
Fed's narrower European-open effect.

## Research hypotheses

1. The fixed 17:05–03:00 CT long-only window has positive net expectancy.
2. The narrower 01:00–02:00 CT interval has a distinct return distribution.
3. Closing order imbalance, when available from a reliable exchange feed,
   changes the conditional distribution of subsequent overnight returns.
4. Overnight liquidity, spread, volatility and scheduled news explain
   variation in executable returns.
5. The effect changes after the introduction of US equity overnight
   trading and must be monitored for structural breaks.

## Data contract

The first research harness accepts quote observations with:
- `timestamp`: timezone-aware timestamp or explicit UTC offset;
- `bid`: executable long liquidation side;
- `ask`: executable long entry side.

Data must be real broker/exchange history with documented provenance.
Do not use interpolated bars, synthetic weekend fills, or forward-filled
quotes to create a trade. Entry is the first quote at/after the configured
local entry time within a bounded delay. Exit is the last quote at/before
the configured local exit time within a bounded staleness tolerance.
America/Chicago timezone rules handle daylight-saving changes.

The current harness uses ask entry/bid exit for its long-side executable
proxy. Researchers must add actual commission, slippage, financing,
contract multiplier, currency conversion and rollover costs for the
instrument and broker before interpreting results. Price-equivalent
commission and slippage inputs are provided for controlled tests, not as
broker defaults.

## Required experiments

- Fixed long baseline: 17:05–03:00 CT.
- Narrow historical window: 01:00–02:00 CT.
- Alternative 20:00–03:00 CT window associated with US equity overnight
  trading hours.
- Long/short/flat comparisons where the data supports directional testing.
- Conditional cohorts: closing imbalance, volatility, spread, liquidity,
  news/calendar, weekday, holiday and contract-roll conditions.
- Compare pre-2021, 2021–2025, 2026 pre-transition, and post-transition
  observations separately. The post-transition sample must be allowed to
  accumulate; do not infer a result from a few sessions.

## Statistical protocol

1. Preserve chronological ordering and use walk-forward train/test windows.
2. Fit thresholds and feature transforms on training data only.
3. Keep a final untouched holdout period.
4. Report net expectancy, median return, win rate, compounded return,
   maximum drawdown, worst session, tail loss, adverse excursion, costs,
   quote coverage and sample count.
5. Use block bootstrap confidence intervals to respect serial dependence.
6. Correct for multiple testing when comparing windows, filters and
   parameter combinations.
7. Run parameter perturbation and subperiod stability checks.
8. Monitor rolling expectancy and structural breaks. A decay alert prompts
   investigation; it must not silently retrain or reverse the strategy.

## Conditional strategy hypothesis

A candidate long is considered only when:
- the historical conditional net-return estimate is positive on the
  training sample and survives the untouched test;
- the confidence interval and sample count support the estimate;
- executable spread and expected costs leave positive net expectancy;
- liquidity and quote freshness meet the data contract;
- event risk and market regime do not invalidate the fitted cohort;
- the portfolio-level monetary survival and margin checks approve exposure.

A negative or inconclusive result means no trade. The model must not force a
long merely because the clock reached 17:05.

## 23/5 market structure

Do not assume the Nasdaq cash-equity overnight session and CME futures
session are identical. Tag observations by the actual instrument venue,
session calendar, liquidity source and trading halt. Treat the exchange
schedule change as a potential structural break and evaluate it separately.

## Deployment gate

No MQL5 integration or live order permission until:
- data provenance is documented;
- the fixed baseline is reproduced;
- costs and contract economics are instrument-specific;
- walk-forward and untouched holdout results are complete;
- tail-risk and account-survival tests pass;
- results are independently reviewed.

Passing source tests validates implementation contracts only. It does not
establish that overnight drift exists or is profitable in any instrument.

## Reproducibility

Run the deterministic synthetic contract suite from the repository root with:

```bash
python -m pip install -r python/requirements.txt
python -m pytest -q tests/test_overnight_drift_research.py
```

The fixture validates timestamp handling, Central Time daylight-saving
conversion, quote freshness, executable long-side bid/ask treatment,
explicit price-equivalent costs and chronological splitting. It does not
substitute for instrument history or a market-performance backtest.

## Conditional feature contract

The initial conditional-data gate is implemented in
`python/autopsy_research/conditional_overnight.py`. Each session row must
carry a unique session identifier, entry timestamp, latest feature
availability timestamp, realized net outcome, and explicitly named numeric
features. Every feature must have been observable no later than entry.
Post-entry availability, naive timestamps, duplicate sessions, and
non-finite feature values are rejected.

The helper performs a chronological train/test split only after validation.
It does not fit thresholds, choose feature directions, or claim an edge.
Those decisions require instrument-specific historical data and a separate
walk-forward evaluation. Closing imbalance must be sourced from a documented
venue feed and timestamped when published, not inferred from later price
movement.

## Training-only conditional cohort evaluator

`python/autopsy_research/conditional_cohort.py` selects one simple
single-feature threshold from the chronological training segment. Candidate
quantile cutoffs and above/below directions are compared only inside that
segment. The selected rule is then frozen and scored against the later
holdout segment. The result includes training and holdout sample counts,
mean and median net returns, and holdout win rate.

This first evaluator is intentionally narrow. It selects one feature,
direction and threshold using training data only, applies Holm correction
across the training candidate family, then evaluates the frozen rule on the
later holdout. It reports a dependence-aware bootstrap confidence interval,
effective holdout sample size, unconditional holdout benchmark and conditional
lift. It does not perform multi-feature optimization or regime adaptation.
A positive synthetic fixture is only a software contract test, not evidence
of a market edge. Real instrument data, minimum sample requirements, costs,
and a final untouched evaluation remain mandatory.


## Broker tick feature construction

`python/autopsy_research/broker_overnight_features.py` validates the broker,
server, symbol, asset class, timestamp, executable bid/ask quotes and
explicit cost metadata before constructing one feature row per overnight
outcome. The feature window ends at the entry timestamp and excludes every
later tick. It reports spread in broker point units, quote activity per
minute, mid-price return volatility and mid-price range.

Quote activity is a sampling/activity proxy, not displayed market depth or
available executable liquidity. Closing order imbalance is emitted only
when the source supplies separate, timestamped buy-side and sell-side trade
volume. It is not inferred from bid/ask movement or tick frequency. A source
without trade-side volume therefore has no closing_imbalance feature.

Scheduled-event features are not yet integrated. They require a separately
versioned calendar feed with event time, publication time, currency or
instrument relevance, impact classification and source provenance. A future
calendar value must not be used before its publication timestamp. Until that
contract is implemented and validated, the evaluator must not claim to
account for scheduled-event risk.

This feature builder is still an offline research adapter. It does not
connect to a broker terminal, download tick history, authorize orders or
establish that the overnight hypothesis is profitable.

## Scheduled-event calendar contract

The module python/autopsy_research/scheduled_event_calendar.py builds
point-in-time scheduled-event features. Each calendar revision carries an
event identifier, event time, publication time, currency, impact class,
source and status. A later revision replaces an earlier revision only after
its publication timestamp. A cancellation is treated as a revision, not as
a permanent deletion from historical knowledge.

Each instrument must be mapped explicitly to relevant currencies. The
feature builder does not guess that mapping. The calendar snapshot must
declare its coverage start, coverage end and retrieval timestamp, and its
coverage must extend through the full forward event horizon for every
entry. This prevents an empty or truncated calendar file from being
mistaken for a zero-event session.

The broker overnight feature builder can attach these calendar fields to
the same pre-entry session row. It records event counts by impact and
minutes until the next known high-impact event. Only revisions published
no later than the entry timestamp are visible. Later schedule changes are
not allowed to rewrite what the model could have known at the time.

This remains a data contract and feature adapter, not an economic-calendar
provider. A live provider, its historical revision archive, feed licensing,
source reliability and symbol-to-currency mapping still need independent
validation. Calendar features are not yet included in a selected conditional
cohort or any MQL5 trading decision.

# AUTOPSY X Ultra-Fast Cognitive Engine

## Purpose

The engine is owned by each registered symbol context. The chart symbol feeds its context directly from OnTick. Off-chart symbols are polled using their own SymbolInfoTick quote during the existing portfolio timer cycle, and duplicate broker timestamps are ignored. Off-chart cadence is sampled by a 100 ms millisecond timer and is therefore not equivalent to the chart symbol's direct tick stream. The timer's fast lane only polls quotes and updates compact cognition state; heavier indicator, portfolio, and account maintenance remains throttled to one second. Repeated polling of an unchanged quote is de-duplicated using timestamp and quote fields. It is designed for bounded constant-time updates and does not perform history copies, indicator-buffer reads, network requests, dynamic allocation, or file I/O in its update method.

## Features maintained

- Mid-price and spread.
- Exponentially smoothed price velocity and acceleration.
- Directional tick imbalance.
- Tick arrival rate and velocity use broker tick timestamps; distinct quote updates sharing one broker millisecond fall back to the terminal's monotonic microsecond counter.
- Smoothed spread baseline.
- Event flags for price acceleration, spread shock, tick burst, and direction reversal.

## Integration boundary

The engine is updated immediately after the existing market-data layer accepts a tick in `AxProcessTick()`. It is observational only. It does not modify scores, signal direction, lot size, campaign state, execution permission, orders, stops, or exits. Existing local execution gates remain the only authority.

GPT remains on the asynchronous timer path. No GPT or HTTP operation is added to `OnTick()`. The millisecond timer does not run the full portfolio maintenance body ten times per second.

## Performance and validation

The update is O(1) and allocation-free by source design. Per-symbol snapshots are exposed through `SAxPortfolioSymbolSnapshot.fastCognition`, so existing portfolio observers can inspect the state without reaching into engine internals. Chart-symbol updates are tick-driven; off-chart updates are timer-polled. No claim is made that timer-polled symbols receive every intermediate tick. The sub-millisecond objective is not a measured benchmark. Actual latency must be measured in MetaTrader under representative broker tick rates and multi-symbol loads. Python source-contract tests do not replace MetaEditor compilation, Strategy Tester replay, or broker execution tests.

## Next integration boundary

After baseline profiling, expose the cognitive snapshot to the existing score/evidence layer as an explicitly observational feature first. Only consider bounded score integration after chronological replay demonstrates incremental predictive value and the feature's missing/stale states are tested.


## Chronological replay harness

Use `python tools/ultrafast_cognition_replay.py INPUT.csv OUTPUT.csv` with a CSV containing `time_msc,bid,ask,point`. Schema-version-3 market snapshots also include `observed_us`, the terminal monotonic microsecond observation clock captured by the existing buffered chart-symbol recorder. The replay uses broker milliseconds when they advance and uses `observed_us` only for distinct quote updates sharing one broker millisecond. It rejects backward broker timestamps and same-millisecond rows without a strictly increasing monotonic timestamp. Input is never sorted and no future rows are used.

The existing market snapshot recorder captures the chart symbol. Off-chart cognition remains timer-polled and is not yet exported by this capture path. The reported processing rate and mean wall time are Python harness throughput only. They are not MQL5 callback latency, terminal scheduling latency, or order execution latency.

Run `python -m pytest -q tests/test_ultrafast_cognition_replay.py tests/test_ultrafast_cognitive_engine.py` for replay and source-contract checks. These tests do not replace Strategy Tester replay, MetaEditor compilation, or broker-side measurement.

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

Use `python tools/ultrafast_cognition_replay.py INPUT.csv OUTPUT.csv` with either a simple CSV containing `time_msc,bid,ask,point` or the per-symbol fast-capture CSV schema. Schema-version-3 market snapshots also include `observed_us`, the terminal monotonic microsecond observation clock captured by the existing buffered chart-symbol recorder. The replay uses broker milliseconds when they advance and uses `observed_us` only for distinct quote updates sharing one broker millisecond. It rejects backward broker timestamps and same-millisecond rows without a strictly increasing monotonic timestamp. Input is never sorted and no future rows are used.

When `InpEnableMarketSnapshots` is enabled, each registered symbol context also owns a separate `FastTickCapture` stream. The same monotonic `observed_us` value is passed to the cognition engine and the capture row, preserving timestamp parity. The fixed 2,048-row ring accepts records in O(1) without allocation or disk I/O. The 100 ms timer lane flushes at most 128 rows per symbol; ring overflow increments a drop counter. Any row-write or flush failure quarantines that stream, retains uncertain rows in memory for the incomplete footer, and prevents retries that could duplicate a partially written batch. Each file ends with a summary record carrying written, dropped, pending, and integrity fields. Chart-symbol and off-chart capture share this per-symbol path, but off-chart input remains timer-sampled and can miss intermediate broker ticks. The existing richer market/decision recorder remains chart-symbol-only. The reported processing rate and mean wall time are Python harness throughput only. They are not MQL5 callback latency, terminal scheduling latency, or order execution latency.

Run `python -m pytest -q tests/test_ultrafast_cognition_replay.py tests/test_ultrafast_cognitive_engine.py` for replay and source-contract checks. These tests do not replace Strategy Tester replay, MetaEditor compilation, or broker-side measurement.


## Multi-symbol fast tick capture

Fast tick capture is enabled and disabled with the existing `InpEnableMarketSnapshots` switch. Each registered symbol receives its own CSV in `MQL5/Files`, with symbol identity, broker time, terminal monotonic observation time, bid/ask/last, tick and real volume, flags, point size, and digits. File names include symbol, EA magic, chart ID, a monotonic session nonce, and local start time, preventing separate chart instances or same-second restarts from sharing a stream. Capture failure never changes signal or execution eligibility. Capture integrity must be checked from the footer before using a file for quantitative replay. The replay reader validates contiguous sequence numbers, single-symbol identity, and a clean SUMMARY footer. It rejects missing footers, dropped rows, pending rows, failed integrity status, sequence gaps, and mixed-symbol files. It preserves file order and does not merge symbols or sort timestamps. Replay each symbol file independently.

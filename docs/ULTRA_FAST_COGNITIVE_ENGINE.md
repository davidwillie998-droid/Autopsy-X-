# AUTOPSY X Ultra-Fast Cognitive Engine

## Purpose

The local cognitive engine maintains a compact, incremental view of the accepted chart-symbol tick stream. It is designed for bounded constant-time updates and does not perform history copies, indicator-buffer reads, network requests, dynamic allocation, or file I/O in its update method.

## Features maintained

- Mid-price and spread.
- Exponentially smoothed price velocity and acceleration.
- Directional tick imbalance.
- Tick arrival rate.
- Smoothed spread baseline.
- Event flags for price acceleration, spread shock, tick burst, and direction reversal.

## Integration boundary

The engine is updated immediately after the existing market-data layer accepts a tick in `AxProcessTick()`. It is observational only. It does not modify scores, signal direction, lot size, campaign state, execution permission, orders, stops, or exits. Existing local execution gates remain the only authority.

GPT remains on the asynchronous timer path. No GPT or HTTP operation is added to `OnTick()`.

## Performance and validation

The update is O(1) and allocation-free by source design. The sub-millisecond objective is not a measured benchmark. Actual latency must be measured in MetaTrader under representative broker tick rates and multi-symbol loads. Python source-contract tests do not replace MetaEditor compilation, Strategy Tester replay, or broker execution tests.

## Next integration boundary

After baseline profiling, expose the cognitive snapshot to the existing score/evidence layer as an explicitly observational feature first. Only consider bounded score integration after chronological replay demonstrates incremental predictive value and the feature's missing/stale states are tested.

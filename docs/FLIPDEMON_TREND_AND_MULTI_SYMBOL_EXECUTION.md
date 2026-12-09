# FlipDemon trend direction and multi-symbol execution

## Direction contract

Every fresh entry route passes through `AxAttemptEntry`. Before sizing or broker preflight, the entry direction must pass `AxHtfConfluenceOk`:

- BUY is allowed only when the completed W1 and D1 institutional direction authorities permit BUY, the configured H4 EMA400 trend filter permits BUY, and M15 precision confirmation permits BUY.
- SELL is allowed only when those same authorities permit SELL.
- Neutral, unavailable, reversal-pending or conflicting directional evidence blocks the entry.
- VWAP and composite-direction checks remain additional entry constraints. They cannot override the W1/D1/H4 direction authority.
- A rejected countertrend score is not reversed into an opposite trade. The EA waits for a new aligned signal.

## Independent symbols

This EA instance is chart-symbol scoped. Its market data, indicators, signal score, entry quote and position manager operate on the chart's `_Symbol`. It is not a single-instance Market Watch scanner.

To trade several pairs concurrently, attach one instance to each desired pair chart and use the same strategy configuration and magic number where appropriate. Each chart instance evaluates its own symbol's tick stream and may submit an aligned entry while another symbol has an open campaign. An open campaign on EURUSD does not by itself set another chart's `g_haveOpenPosition` or block its GBPJPY signal.

Each instance still performs fresh account-wide exposure, adaptive survival-capacity, margin and broker checks. Those controls are shared constraints on aggregate account risk, not a queue that waits for another pair's campaign to close. If aggregate capacity is exhausted or cannot be verified, the new entry must be blocked. A valid signal is not permission to bypass account safety.

The durable position, virtual-exit and pyramid registries are initialized with the chart symbol and magic number. Do not manually copy or rename their files between symbols. Use distinct chart instances and allow each instance to initialize and reconcile its own symbol-scoped records.

## Operational boundary

This is multi-chart independent execution, not automatic one-chart scanning of every Market Watch symbol. Automatic multi-symbol scanning inside one chart would require separate per-symbol market-data handles, strategy-engine state, pending-entry state, lifecycle state and durable registry ownership. It must not be approximated by temporarily changing `_Symbol` or sharing the current chart's indicator objects.

## Validation

Static regression tests verify the hard trend gate is inside the central entry funnel and that the funnel does not use a global open-position flag to serialize different chart symbols. MetaEditor compilation, multi-chart Strategy Tester validation and demo broker execution remain separate required checks. No live-performance claim follows from static tests.

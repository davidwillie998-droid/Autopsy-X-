# Structural Momentum Intelligence

## Scope

This is an independent native MQL5 reconstruction of the documented behaviours of three TradingView community indicators:

- RSI trendlines and regular RSI divergence.
- Filtered pivot trendlines with three-touch validation and prior-break retirement.
- ATR-buffered trendline breakouts confirmed by relative tick volume.

It is not copied Pine Script and does not claim bit-for-bit parity with the TradingView scripts or their authors' implementations.

## Architecture

`CStructuralMomentumIntelligence` owns one symbol/timeframe context. `CStructuralMomentumPortfolioRegistry` owns an independent context for every configured portfolio symbol. Each context owns its own RSI(14) and ATR handles, reads completed bars only, and emits each event once per closed bar.

The engine reports:

- Filtered descending-resistance breaks to the upside.
- Filtered ascending-support breaks to the downside.
- RSI trendline breaks using the same confirmed price-pivot anchors.
- Regular bullish and bearish RSI divergence.
- Relative tick-volume ratio and trendline touch counts.

A price trendline needs two confirmed pivots, a minimum five-bar anchor separation, at least three ATR-tolerant touches, no earlier closed-bar violation, an ATR breakout buffer and tick volume above its configured moving-average ratio.

## AUTOPSY X wiring

- Initialized from the same resolved symbol universe as `CMultiSymbolPortfolioContext`.
- Updated from both the accepted chart-tick path and `OnTimer`; each engine internally throttles work to a new completed bar.
- Used by both the single-symbol chart entry funnel and multi-symbol portfolio entry funnel.
- When the veto is enabled, a missing, uninitialized or stale symbol-owned snapshot blocks a new entry. A confirmed volume-backed breakout against the requested direction also blocks it.
- RSI trendline and divergence events are observational/alert signals. They do not independently authorize trades or override the existing W1/D1/H4, portfolio, account-risk, margin, execution or campaign gates.
- Optional terminal alerts are disabled by default.
- Indicator handles are released in `OnDeinit`.

## Initial settings

| Setting | Default |
|---|---:|
| Timeframe | M15 |
| RSI period | 14 |
| ATR period | 14 |
| Pivot wing | 2 |
| Lookback | 160 bars |
| Volume average | 20 bars |
| Minimum trendline touches | 3 |
| Touch tolerance | 0.15 ATR |
| Breakout buffer | 0.10 ATR |
| Minimum relative tick volume | 1.20 |

These are initial engineering defaults, not optimized or validated trading parameters. Tick volume is a broker-feed activity proxy, not centralized exchange volume. Validate separately for each broker and instrument.

## Validation still required

- Native MetaEditor compile with zero errors and zero warnings.
- Strategy Tester tests for pivot confirmation, line retirement, breakout buffer, low-volume rejection, divergence, duplicate alert suppression, history warm-up and restart.
- Per-symbol replay for XAUUSD, USDCHF, AUDNZD, XAGUSD, GBPJPY and Deriv Volatility 75 where the broker exposes the symbol.
- Forward testing on demo accounts before enabling live execution.

No profitability, backtest or live-trading claim is made by this implementation.

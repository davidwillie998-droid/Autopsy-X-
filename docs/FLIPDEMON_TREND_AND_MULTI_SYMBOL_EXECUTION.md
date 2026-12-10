# FlipDemon trend direction and multi-symbol execution

## Direction contract

Every fresh entry route passes through `AxAttemptEntry`. Before sizing or broker preflight, the entry direction must pass `AxHtfConfluenceOk`:

- BUY is allowed only when the completed W1 and D1 institutional direction authorities permit BUY, the configured H4 EMA400 trend filter permits BUY, and M15 precision confirmation permits BUY.
- SELL is allowed only when those same authorities permit SELL.
- Neutral, unavailable, reversal-pending or conflicting directional evidence blocks the entry.
- VWAP and composite-direction checks remain additional entry constraints. They cannot override the W1/D1/H4 direction authority.
- A rejected countertrend score is not reversed into an opposite trade. The EA waits for a new aligned signal.

## One-chart portfolio scanning

A single EA instance can configure `InpPortfolioSymbols` as a comma-separated symbol list. Its portfolio context creates independent market-data, trend and scoring state for each configured symbol, then publishes symbol-specific snapshots. A symbol with unavailable history is not allowed to authorize an entry; other initialized symbol contexts continue updating.

This scanner is currently an independent analysis and signal-scoring layer. The live `AxAttemptEntry` funnel, pending-entry state and core execution engines remain chart-symbol scoped. A BUY or SELL candidate on another configured symbol is not yet routed to a broker order. The EA must not call the chart-symbol entry funnel for another symbol or temporarily mutate `_Symbol`.

The hedging broker snapshot now has an account-wide `RefreshAll(magic)` path. It records each matching position's own symbol, ticket, identifier, quote-protection status and volume. Signal-based exit evaluation still uses the chart symbol's score and ExitEngine, so it is restricted to that symbol and its own campaign. A chart-symbol exit must never liquidate another pair's independent campaign. Account-level risk shutdown remains account-wide.

## Durable lifecycle boundary

Position-state, virtual-exit, pyramid-campaign and close-ledger persistence is still initialized with the chart symbol and magic number. That storage scope must be upgraded, with migration and restart tests, before cross-symbol order routing and full cross-symbol campaign management can be enabled. Until then, do not treat the account-wide broker snapshot as proof that all other-symbol campaigns have complete durable lifecycle coverage.

## Required next execution work

Before enabling multi-symbol orders, the EA still needs:

1. Durable registries shared or partitioned by symbol with explicit ownership, migration and restart recovery.
2. A symbol-scoped entry context containing its own quotes, indicator engines, direction gate, pending-entry state, broker preflight and execution routing.
3. Independent campaign exit evaluation for each symbol, with full-volume exits and no cross-symbol liquidation.
4. Account-wide distributed-risk reservations that receive the correct symbol and stop/volume intent for every candidate.
5. Regression coverage for simultaneous candidates, an open campaign on one pair while another enters, invalid symbol isolation, and multi-symbol restart recovery.

## Validation

Static regression tests verify the hard trend gate is inside the central entry funnel, that the portfolio scanner keeps independent symbol contexts, and that chart-symbol exit signals cannot liquidate unrelated symbol campaigns. MetaEditor compilation, multi-symbol Strategy Tester validation and demo broker execution remain separate required checks. No live-performance claim follows from static tests.

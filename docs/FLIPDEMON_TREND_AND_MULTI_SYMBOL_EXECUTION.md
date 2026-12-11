# FlipDemon Trend and Multi-Symbol Execution

## Execution authority

A single chart instance scans a configured symbol universe through independent symbol-owned market, signal, regime, trend, risk and entry-plan contexts. The timer selects the strongest fresh eligible opportunity, then routes it through the portfolio execution controller.

The LIVE route performs a fresh symbol-owned entry-plan build, symbol-specific risk eligibility, adaptive monetary sizing, account-wide exposure approval, broker preflight, durable campaign-intent preparation, optional distributed reservation, exact broker order attribution, confirmed-fill lifecycle persistence and account-risk reconciliation. The controller does not submit another order while an earlier broker outcome remains unresolved.

Confirmed positions are keyed by broker position identifier and stored in symbol-partitioned position, restart, virtual-exit, campaign and close ledgers. Off-chart positions are refreshed and managed from the timer, not from chart-symbol ticks. Full campaign exits remain scoped to the matching symbol and campaign. A failed persistence or reconciliation step locks new entries while existing broker protection and recovery remain active.

## Execution modes

- **ANALYSIS_ONLY:** scans and reports opportunities. It sends no broker orders and remains the default.
- **PAPER_EXECUTION:** multi-symbol PAPER uses an independent virtual-fill engine. It records simulated entries and full exits in an append-only, flushed journal, replays open campaigns after restart, marks positions from each symbol's bid/ask, and closes the full campaign at its stop, target or a confirmed opposite signal. The journal is isolated by account, server and magic number, and remains stable when the configured symbol list changes. Any still-open campaign from the prior list is retained and managed after restart. PAPER uses a dedicated direction gate that honours the operator's emergency and long/short controls, while the broker-facing entry gate remains LIVE-only. It has no broker-order API and never falls through to CTrade or OrderSend. Existing virtual stop-risk and estimated round-trip commission are deducted from remaining monetary capacity before another paper lot is sized. Same-direction campaigns are not subject to an arbitrary EA position-count ceiling; opposing campaigns on one symbol are refused until the current direction has fully exited.
- **LIVE_EXECUTION:** multi-symbol routing is available on accounts where the broker permits the requested operation, when per-symbol adapters, durable registries, broker preflight, account-risk gates and recovery prerequisites are ready. Startup captures account capability independently of the chart symbol, then initializes each configured symbol's execution adapter. Netting and hedging ticket lifecycles are supported; exchange-account lifecycle remains blocked until separately validated. There is no demo-account-only gate. Selecting LIVE explicitly authorizes broker orders, so native compilation, Strategy Tester coverage and controlled broker validation remain mandatory before deployment. Emergency direction controls, broker permissions, account risk shutdowns and unresolved recovery locks remain authoritative.

## Position and risk policy

There is no fixed account-wide 2% risk ceiling and no arbitrary EA open-position count limit. Hedging accounts can hold independently managed same-direction tickets as broker metadata, monetary exposure, margin and durable capacity permit. On netting/exchange accounts, a symbol must be flat before a new portfolio campaign is opened, because the broker merges same-symbol orders into one position identifier and the current campaign journal requires unambiguous order ownership. This is a broker-model constraint, not an EA-wide position cap. Lot size is calculated from the current symbol's broker metadata, stop distance, costs and the adaptive monetary capacity available after existing exposure and reservations. Monetary exposure, margin, broker constraints, durable state and unresolved order intents can still reject an entry.

Positions are managed as complete campaigns. Partial profit exits and trailing-stop execution remain disabled. A campaign is closed through its full-close lifecycle when its exit authority is triggered, with exact deal history and fees reconciled before its realized result is applied to the correct symbol and campaign.

## Validation boundary

Python contract tests and repository static checks verify source-level invariants, not MetaTrader runtime behavior. Native MetaEditor compilation, MT5 Strategy Tester runs, broker-specific hedging/netting checks, and controlled demo forward testing are required before live deployment. A source-level pass must never be reported as native compilation or trading-performance evidence.

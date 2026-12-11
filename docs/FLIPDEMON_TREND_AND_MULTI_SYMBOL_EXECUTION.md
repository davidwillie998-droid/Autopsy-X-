# FlipDemon Trend and Multi-Symbol Execution

## Execution authority

A single chart instance scans a configured symbol universe through independent symbol-owned market, signal, regime, trend, risk and entry-plan contexts. The timer selects the strongest fresh eligible opportunity, then routes it through the portfolio execution controller.

The LIVE route performs a fresh symbol-owned entry-plan build, symbol-specific risk eligibility, adaptive monetary sizing, account-wide exposure approval, broker preflight, durable campaign-intent preparation, optional distributed reservation, exact broker order attribution, confirmed-fill lifecycle persistence and account-risk reconciliation. The controller does not submit another order while an earlier broker outcome remains unresolved.

Confirmed positions are keyed by broker position identifier and stored in symbol-partitioned position, restart, virtual-exit, campaign and close ledgers. Off-chart positions are refreshed and managed from the timer, not from chart-symbol ticks. Full campaign exits remain scoped to the matching symbol and campaign. A failed persistence or reconciliation step locks new entries while existing broker protection and recovery remain active.

## Execution modes

- **ANALYSIS_ONLY:** scans and reports opportunities. It sends no broker orders and remains the default.
- **PAPER_EXECUTION:** multi-symbol PAPER is refused because a complete simulated-fill and virtual lifecycle is not available. It must never fall through to the real broker adapter.
- **LIVE_EXECUTION:** multi-symbol routing is available only when per-symbol adapters, durable registries, broker preflight, account-risk gates and recovery prerequisites are ready. Emergency direction controls and account risk shutdowns remain authoritative.

## Position and risk policy

There is no fixed account-wide 2% risk ceiling and no arbitrary EA open-position count limit. Hedging accounts can hold independently managed same-direction tickets as broker metadata, monetary exposure, margin and durable capacity permit. On netting/exchange accounts, a symbol must be flat before a new portfolio campaign is opened, because the broker merges same-symbol orders into one position identifier and the current campaign journal requires unambiguous order ownership. This is a broker-model constraint, not an EA-wide position cap. Lot size is calculated from the current symbol's broker metadata, stop distance, costs and the adaptive monetary capacity available after existing exposure and reservations. Monetary exposure, margin, broker constraints, durable state and unresolved order intents can still reject an entry.

Positions are managed as complete campaigns. Partial profit exits and trailing-stop execution remain disabled. A campaign is closed through its full-close lifecycle when its exit authority is triggered, with exact deal history and fees reconciled before its realized result is applied to the correct symbol and campaign.

## Validation boundary

Python contract tests and repository static checks verify source-level invariants, not MetaTrader runtime behavior. Native MetaEditor compilation, MT5 Strategy Tester runs, broker-specific hedging/netting checks, and controlled demo forward testing are required before live deployment. A source-level pass must never be reported as native compilation or trading-performance evidence.

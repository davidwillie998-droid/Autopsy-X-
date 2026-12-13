# Adaptive Dual-Module Pyramid EA

## Scope and symbol selection

The EA is `MQL5/Experts/AutopsyX/Adaptive_DualModule_Pyramid.mq5`. It trades only the chart's selected symbol (`_Symbol`) and uses the selected chart timeframe by default. Attach it to the desired instrument and timeframe. No instrument name is embedded in its trading logic.

Module A and Module B use separate magic numbers, indicator handles, initial-R terminal globals, basket scans, lot budgets and log labels. The account must be a hedging account. The EA rejects netting accounts because netting merges exposure and cannot preserve the intended independent module identity. Turning a module off blocks its new entries and additions, but the EA continues managing existing positions from that module.

## Inputs and defaults

| Input | Default | Purpose and rationale |
|---|---:|---|
| Module A / B switches | true / true | Each strategy can be independently enabled. |
| Magic A / B | 26121311 / 26121312 | Separate position attribution and persisted initial R. |
| Signal timeframe | Current chart | Allows symbol and timeframe selection without code edits. |
| Maximum spread | 40 points | Rejects expensive entries/adds; tune to symbol digits and broker conditions. |
| Deviation | 20 points | Requested execution tolerance, not a guarantee of fill quality. |
| Maximum open baskets per selected symbol | 2 | One basket per module, two in total. |
| Daily loss lock | 3.0% of day-start equity | Blocks new entries and additions after the threshold; does not disable management of open positions. |
| Account mode | Hedging required, enforced at initialization | Netting merges exposure and cannot preserve independent module positions or magic-number separation. |
| A trend filter | MA slope and price side | Requires rising/falling EMA and close on the matching side. |
| A higher-timeframe confirmation | disabled by default | Optional H4 EMA direction confirmation. |
| A EMA / slope bars | 50 / 5 | Baseline trend filter; values require out-of-sample validation. |
| A ATR / retest distance | 14 / 0.30 ATR | Volatility-scaled pullback proximity. |
| A initial stop | 1.80 ATR | Initial protective distance, sized in money from equity and symbol valuation. |
| A initial risk | 0.40% equity | Conservative development starting point, not a performance claim. |
| A add risk budget | 1.20% equity | Total modeled open risk allowance for that module's basket. |
| A add spacing | 1.00 ATR, widened by 0.25 per add | Adds require favorable movement and a profitable basket. |
| A add multiplier | 1.30, hard cap 1.50 | Geometric progression is restrained. |
| A max adds / total lots | 4 / 10.0 | At most five entries including the initial entry; broker volume limits still apply. |
| B Williams %R | 14 periods | Standard oscillator lookback. |
| B oversold / overbought | -95 / -5 | Extreme readings, deliberately stricter than common -80/-20 bands. |
| B confirmation | Higher low / lower high or MA reclaim | Requires a completed-bar reversal confirmation, not the oscillator alone. |
| B MA / ATR / stop | 20 / 14 / 1.60 ATR | Confirmation average, volatility estimate and initial stop. |
| B initial risk | 0.25% equity | Separate, smaller reversal-module starting risk. |
| B add risk budget | 0.75% equity | Separate basket risk allowance. |
| B add spacing | 1.00 ATR, widened by 0.25 per add | Adds only after favorable movement while the basket remains profitable. |
| B add multiplier | 1.20, hard cap 1.50 | Lower default progression for counter-trend exposure. |
| B max adds / total lots | 2 / 5.0 | At most three entries including the initial entry. |
| Break-even after each add | Mandatory | After every confirmed add, request and verify a cost-aware combined break-even stop on all basket legs. Adds are blocked and execution quarantined if protection cannot be confirmed. |
| Swap and commission | included | Used in basket net P/L and break-even diagnostics. |
| MA stop trail | true | Module A trails behind its EMA and ATR buffer. |

## Strategy behaviour

### Module A: MA retest continuation
- EMA slope and close location define direction. Optional higher-timeframe EMA confirmation must agree.
- Entry requires a completed pullback candle followed by a completed rejection candle closing back through the MA in trend direction.
- Adds require positive basket net P/L, a favorable move from the latest filled entry of at least the ATR step for that add tier, and a valid stop/risk calculation.
- The next target lot is previous filled lot multiplied by the configured factor. The factor is clamped to the configured cap, which must not exceed 1.50. Equity/stop-based risk sizing, basket budget and total-lot cap can reduce the target.

### Module B: Williams %R reversal
- A buy requires %R at/below the oversold threshold and either a higher low or MA reclaim, confirmed by a bullish completed candle.
- A sell requires %R at/above the overbought threshold and either a lower high or MA rejection, confirmed by a bearish completed candle.
- Module B has its own magic number, indicator handles, initial-R state and risk budget.
- Adds require positive basket net P/L and favorable ATR movement. It does not read Module A's position state.

## Risk accounting and execution limits

- The former fixed 2% per-basket ceiling has been removed from the EA inputs, entry sizing, add sizing, post-fill checks and initialization validation. There is no replacement global 2% ceiling. Module-specific initial-risk and add-risk inputs remain configurable controls, not a universal account-wide cap.

- Each initial position's planned 1R is calculated using `OrderCalcProfit` from the current equity-derived lot size and initial stop distance. The amount is stored in a terminal global variable keyed by symbol and module magic.
- Open risk is calculated from each position's broker-side stop and converted to R using the stored initial 1R. The log reports open risk in R and as a percentage of current equity.
- Lot sizing uses current equity, symbol-aware `OrderCalcProfit`, broker volume minimum/maximum/step, and the protective stop. It does not use a fixed account-balance amount.
- No fixed universal 2% basket-risk ceiling is applied. Initial entries use each module's own equity-based initial-risk input. Additions are sized against that module's configured add-risk budget, current basket risk, lot cap, stop distance and broker constraints.
- Spread and the shared account/server daily-loss lock gate new orders. A missing server timestamp fails closed rather than resetting the daily baseline. Swap and deal commission/fees are included in basket net and break-even estimates when enabled.
- Break-even stop changes are requests to the broker. Freeze/stops levels, market closure, execution rejection, gaps and slippage can prevent the intended protection or cause realized loss to exceed modeled stop risk.
- A durable terminal-global order-intent journal is flushed before each broker request. Startup reconciliation compares the recorded direction, requested volume, prior exposure and current positions. Ambiguous or incomplete recovery leaves execution quarantined.
- Each synchronous order response is reconciled against the live position count and volume for that symbol, magic number and direction. Initial entries are also capped by the module's configured total-lot limit. Confirmed initial 1R is persisted inside the order-confirmation path, before the journal is cleared.
- Initial and add stops are aligned to the symbol tick size and checked against broker stop/freeze distance before submission. Stop modifications preserve any existing take-profit value. Existing-position stop management is evaluated on every tick; add eligibility and new entries remain gated to completed-bar timing. If a trailing-stop modification cannot be confirmed, that module's additions are blocked for that management pass.
- A basket is treated as having a valid aggregate stop only when every ticket has an individual broker-side stop. Partial protection is not reported as complete protection. Ambiguous placement/timeout/connection outcomes, or a mismatch between reported fill volume and observed position volume, persist an execution quarantine for that account/server/symbol. New orders remain blocked until the operator reconciles broker orders, deals and positions, then deliberately clears the corresponding `AXDM_Q_...` terminal global variable. Do not clear it merely to resume trading.
- The current log's combined average and break-even telemetry is source-level functionality, not proof of exact broker-accounting reconciliation. Startup recovery is conservative: if an intent cannot be matched exactly to the expected position-volume delta, execution remains quarantined for operator reconciliation. Validate deal commissions, partial fills and restart recovery on the target broker before relying on it.

## 3x versus capped sizing: geometric exposure illustration

This is arithmetic, not a backtest. It assumes one initial lot and four adds, with no risk-budget reduction, no lot-step rounding and no broker cap.

| Progression | Leg lots | Total lots |
|---|---|---:|
| Uncapped 3x | 1, 3, 9, 27, 81 | 121.00 |
| 1.3x | 1, 1.3, 1.69, 2.197, 2.8561 | 9.0431 |
| 1.5x hard-cap comparison | 1, 1.5, 2.25, 3.375, 5.0625 | 13.1875 |

At the same initial lot, the 1.3x stack is about 13.4 times smaller in gross lots than the 3x stack. The 1.5x stack is about 9.2 times smaller. Actual EA exposure is further constrained by risk budgets, lot caps, stop distance, symbol contract specifications and broker limits. Gross lots alone do not quantify tail loss.

## Validation plan

1. Select one instrument and timeframe in MT5. Validate symbol digits, tick size/value, contract size, volume step, stop/freeze levels, spread, commissions, swap and trading sessions.
2. Compile with native MetaEditor. Require zero errors and zero warnings. Review every warning rather than suppressing it.
3. Run a chronological split: first 70% of available history for development, final 30% held untouched for out-of-sample evaluation.
4. Walk forward with 24-month development windows and 6-month forward windows, advancing six months, where history allows. Freeze parameters before each forward segment.
5. Run independent Module A only, Module B only, and both together. Compare module-level and combined equity curves and verify disabling one module never stops management of its existing positions.
6. Stress each module with the full allowed add stack, then return price to the first entry and beyond the basket stop. Repeat with 2x/3x spread, adverse slippage, swap rollover, a weekend gap and a high-impact news gap. Record stop requests, actual fills, maximum adverse excursion and realized loss.
7. Report campaign expectancy in R, win rate, profit factor, trade count, maximum equity drawdown in money and percent, largest basket risk in R and equity percent, slippage/cost contribution, and holding time.
8. Estimate risk of ruin only from a sufficiently large, out-of-sample campaign-return sample, with a declared ruin threshold and bootstrap/Monte Carlo confidence interval. If the sample is small, mark the estimate unreliable.

## Current evidence status

- Source implementation: committed to the feature branch.
- Initial module total-lot caps, per-tick existing-position protection checks, per-ticket stop-direction validation, broker tick-size/stop-distance checks, durable intent journaling, conservative startup reconciliation, mandatory break-even verification, post-fill risk checks, and indicator-handle cleanup on initialization failure: implemented in source, pending full regression and native compilation.
- Static source-contract test: added, CI result pending.
- MetaEditor compile: NOT RUN.
- MT5 Strategy Tester: NOT RUN.
- Broker demo execution: NOT RUN.
- Out-of-sample and walk-forward: NOT RUN.
- Full-stack reversal, news-gap and spread stress tests: NOT RUN.
- Expectancy, win rate, max drawdown, risk of ruin and trade count: NOT AVAILABLE. No performance metrics are claimed.
- The geometric 3x versus capped comparison above is theoretical lot arithmetic only.

Do not treat source inspection or passing static tests as production readiness. Do not enable live execution until native compile, tester, broker execution, partial-fill handling and restart recovery are verified.

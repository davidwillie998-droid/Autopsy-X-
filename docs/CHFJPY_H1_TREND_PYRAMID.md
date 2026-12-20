# CHFJPY H1 Trend-Continuation Pyramid EA

## Status and scope

This is an isolated MT5 Expert Advisor at `MQL5/Experts/AutopsyX/CHFJPY_H1_TrendPyramid.mq5`. It is not the production FlipDemon execution engine. The default symbol is CHFJPY and the signal timeframe is H1. The EA requires a hedging account because its per-entry risk ledger and add attribution rely on distinct position tickets. It refuses initialization on netting accounts when `InpRequireHedgingAccount=true`.

The implementation is source-committed. It has **not** been compiled by native MetaEditor, run in Strategy Tester, or forward-tested with a broker. No expectancy, drawdown, risk-of-ruin, or trade-count result is available yet.

## Inputs and defaults

| Input | Default | Reason |
|---|---:|---|
| Trade symbol / timeframe | CHFJPY / H1 | Requested first validation instrument and timeframe. |
| Trend mode | Structure AND EMA slope | Conservative initial gate: lower swing highs, lower swing lows, and falling EMA. Structure-only and MA-only are selectable. |
| Structure lookback | 120 bars | Provides several H1 swing opportunities without using an excessive history window. |
| Pivot left/right | 2 / 2 bars | Confirms pivots using completed bars, avoiding an unconfirmed current-bar pivot. |
| EMA / slope window | 50 / 5 bars | Medium-term direction and short recent slope confirmation. |
| Minimum EMA slope | 1 pip | Rejects nearly flat averages; must be calibrated out of sample. |
| ATR | 14 | Standard volatility reference for protective-stop buffers. |
| Pullback proximity | 12 pips to EMA, 15 pips to swing high | Requires the rejection candle to occur near a reference level. These are provisional CHFJPY H1 starting values, not optimized results. |
| Initial stop buffer | 0.25 ATR | Places the initial stop beyond the rejection/swing structure. |
| Structure trail buffer | 0.25 ATR | Keeps the sell basket stop above confirmed swing structure. |
| Maximum adds | 4 | One initial entry plus four adds reproduces the five-entry observed structure. |
| Initial risk | 0.50% equity | Small test baseline. Initial stop defines 1R. |
| Add lot factor | 2.00, taper 0.23, floor 1.20 | Target ratios approximately 2.00, 1.77, 1.54, 1.31 across four adds, close to the supplied 2.0, 1.7, 1.5, 1.3 shape. |
| Add spacing | 20, 31, 45, 46 pips, then +8 pips per later tier | Uses the supplied observed gaps first; later tiers continue widening if the max-add input is raised. |
| Per-add lot cap | 10.00 lots | Matches the largest observed single leg; broker volume limits still apply. |
| Basket lot cap | 30.00 lots | Above the observed 26.79-lot stack while retaining a hard configurable ceiling. |
| Maximum basket risk | 3.00R | Caps total modeled loss at the common protective stop. With 0.50% initial 1R, this is initially about 1.50% of starting equity, before equity and costs change. |
| Maximum add risk | 0.75R | Prevents one pyramid leg consuming the entire basket risk allowance. |
| Basket break-even | After add 2 | Moves all sell stops to net break-even, including current swap and recorded commissions, only when that stop tightens protection. |
| Daily loss limit | 3.00% equity | Blocks new entries/adds for the remainder of the broker-server day; existing positions continue to be managed and retain broker-side stops. |
| Maximum spread | 35 points | Rejects wide quotes; for a 3-digit CHFJPY quote this is 3.5 pips. |
| Deviation | 20 points | Requested execution tolerance; actual fills and slippage must be measured in tester/demo logs. |
| Swap and commission | Included | Used in basket floating net, break-even, and retracement diagnostics. |

All inputs are configurable in the EA. The first four add gaps use the observed calibration. If the configured maximum add count exceeds four, the fifth and later gaps widen by the configurable additional increment.

## Strategy rules

1. A downtrend is required. Structure mode requires the two latest confirmed swing highs and swing lows to be lower. MA mode requires a falling EMA slope and price below the EMA. Combined mode requires both.
2. An entry is a completed bullish pullback candle followed by a completed bearish rejection candle. The rejection high must be near the EMA or latest confirmed swing high, and the rejection close must break the prior candle low.
3. Adds require the basket's net floating P/L to be positive after current swap and recorded commissions. Price must have moved the configured tier distance below the latest entry. A fresh pullback rejection and a still-valid downtrend are required.
4. Each add targets the previous filled leg's lot size multiplied by a tapering factor. Actual lots are then reduced, if needed, by per-add risk, basket risk, per-add lots, basket lots, and broker volume constraints. Lot targets never override risk limits.
5. The common basket stop trails only in the protective direction behind confirmed swing structure. After add 2, the EA proposes a cost-adjusted basket break-even stop, but never widens an existing stop.
6. Missing stop or failed valuation data blocks further additions. Daily loss lockout blocks new exposure but does not stop management of existing positions.

## Risk accounting

- Initial risk money is the realized lot volume multiplied by the initial stop loss calculated with `OrderCalcProfit`. This is 1R for the campaign and is persisted in a terminal global variable across EA restarts.
- Each open leg's loss at the current basket stop is reported in R. Total open risk is the sum of negative leg P/L at that stop, divided by initial 1R. It is also shown as a percentage of current equity.
- The dashboard and journal report the combined break-even price and projected basket net P/L if price returns to each open entry price. Negative projected P/L is also shown as a percentage of current equity.
- Risk estimates are stop-based approximations. Gaps, spread expansion, slippage, commissions not yet charged, swap changes, rejected stop modifications, and broker execution can produce worse realized outcomes.
- The EA does not promise fills at the requested price. Broker minimum stop distance, freeze levels, volume constraints, and market availability remain authoritative.

## Test plan

### 1. Data and environment
- Export CHFJPY H1 data with real ticks where available, variable spread, commission and swap settings matching the intended broker account.
- Confirm symbol digits, tick size/value, contract size, volume step, stops/freeze levels, trading hours and swap triple-day rules.
- Use a hedging demo account. Verify the EA refuses netting mode when per-leg reporting is required.

### 2. Chronological out-of-sample split
- Reserve the most recent 30% of the available history as untouched out-of-sample data.
- Use the earlier 70% for initial calibration only. Do not tune on the held-out period.
- Include trending, ranging, high-volatility, low-volatility and policy/news shock regimes. Record the exact date boundaries and data source.

### 3. Walk-forward
- Use rolling 24-month development windows followed by 6-month forward windows, advancing by 6 months, where sufficient history exists.
- Freeze parameters before each forward window. Aggregate only the forward-window results for the primary performance report.
- Run a sensitivity grid around EMA period, pivot confirmation, pullback proximity, ATR buffers, add gaps, taper, and R limits. Reject parameter sets whose performance depends on a narrow single value.

### 4. Required reversal stress test
- Construct a scenario with all five entries filled and the full configured stack open.
- Force price to retrace to the first entry, then beyond the basket break-even and the active structure stop.
- Record each leg's P/L at the first-entry price, total basket P/L including swap and commission, equity drawdown, total open risk in R and % equity, stop modification requests, actual fills, and worst observed slippage.
- Repeat with spread widened to 2x and 3x normal, adverse slippage, a swap rollover, and a gap through the stop. A stop-market gap may exceed the modeled 3R cap; report this explicitly rather than assuming the stop guarantees a maximum loss.
- Verify no additional order is opened after basket risk, lot, daily loss, spread, or broker constraints are breached.

### 5. Reporting requirements
Report per forward segment and combined out-of-sample:
- Trade and campaign count, win rate, average win/loss in R, expectancy in R per campaign, profit factor, and average holding time.
- Maximum equity drawdown (money and %), maximum adverse excursion, maximum favorable excursion, maximum basket lots, and maximum concurrent baskets.
- Maximum observed basket risk in R and % equity, plus slippage/spread/swap/commission contribution.
- Risk-of-ruin estimate only after defining a ruin threshold and estimating the distribution of independent campaign returns. Use bootstrap or Monte Carlo on out-of-sample campaign R with confidence intervals; disclose sample size and model assumptions. With a small sample, report the estimate as unreliable or omit it.
- Trade count and sample-size limitations. A single winning campaign is not evidence of positive expectancy.

## Current validation record

| Check | Status |
|---|---|
| Source committed to feature branch | Complete |
| Static contract test | Added, pending CI |
| Native MetaEditor compile | Not run |
| MT5 Strategy Tester | Not run |
| Out-of-sample / walk-forward | Not run |
| Five-leg reversal stress test | Not run |
| Broker demo execution | Not run |
| Expectancy / max drawdown / risk of ruin | Not available |

Do not enable live trading based on source inspection alone.

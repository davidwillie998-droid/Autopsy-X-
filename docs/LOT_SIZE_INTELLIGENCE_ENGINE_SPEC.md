# AUTOPSY X Hybrid Lot-Size Intelligence Engine

**Status:** Engineering specification, not yet wired as a new sizing authority  
**EA:** FlipDemon Extreme MT5  
**Default execution mode:** `AX_EXEC_ANALYSIS_ONLY`  
**Design rule:** Opportunity intelligence may allocate risk more intelligently. It may never manufacture risk capacity.

## 1. Objective

Replace simplistic fixed-lot thinking with one broker-aware decision engine that determines:

1. Whether an entry is affordable at all.
2. The largest volume whose stop-loss exposure fits the approved monetary risk budget.
3. Whether spread, commission, slippage, volatility and liquidity make that volume economically sensible.
4. Whether the account should allocate a small, normal or larger share of its remaining risk budget to the opportunity.
5. Whether the account can safely support one position or several concurrent campaign legs.
6. Whether a proposed add improves a winning, protected campaign without breaching aggregate account risk.

The engine must be able to calculate 0.01, 0.02, 0.05, 0.10, 1.00, 5.00 or 7.00 lots when the broker's contract economics and all risk checks genuinely permit that volume. Those are possible outputs, never hard-coded targets.

## 2. Existing-source baseline and constraints

The current branch already contains important pieces:

- `CRiskEngine::CalculateLotSize()` calculates initial volume from equity, configured risk percentage, entry price and actual stop distance using `OrderCalcProfit()`.
- `CMarketData::NormalizeVolume()` rounds down to the broker's volume step and rejects a raw volume below the broker minimum. It must not round up.
- `CAccountRiskCalculator` scans broker-visible positions and remaining pending-order volume, calculates monetary stop risk in account currency, and rejects unknown or unprotected exposure.
- `CAccountRiskCoordinator` serializes final risk evaluation and order submission within the terminal.
- `CMarginGuard` uses `OrderCalcMargin()` and can reduce an already risk-sized volume to fit the available margin budget.
- The Adaptive Flip Engine (AFE) and Account Flip Engine currently act as risk reducers. Their multipliers are bounded at or below 1.0.
- Spread-cost intelligence, execution-quality observations and order-book impact-cost sizing already exist in the EA.

### Hard constraints that must not be bypassed

 - The current source still contains a fixed **2.0% account-wide stop-risk ceiling** and `CRiskEngine` clamps per-entry risk to 2.0%. These are implementation facts, not accepted permanent design limits. They must be replaced through a dedicated, tested adaptive survival-policy change, not bypassed inside the lot calculator.
- The current constructor defaults to one open position and one per symbol. `Configure()` already treats zero as disabling those software count ceilings. The adaptive allocator must own capacity selection; broker directional-volume limits, margin, aggregate loss tolerance, concentration and campaign integrity remain binding.
- No universal lot-size, position-count or risk-percent target is prescribed. The engine computes a permitted allocation from current account state and approved survival policy. A zero-risk result means no trade.
- `AX_EXEC_ANALYSIS_ONLY` remains the default. A sizing calculation or dashboard approval does not authorize an order.
- Unknown account exposure, missing stops, invalid broker metadata, failed profit/margin calculations, stale recovery state or failed risk-audit persistence must block new exposure.
- Daily/weekly loss locks, drawdown protection, execution-quality gates, spread checks, broker limits and the kill switch remain independent hard gates.

If a separate approved project decision changes the account-wide stop-risk ceiling in the future, it must be handled as a dedicated risk-policy change with its own audit and tests. It must not be hidden inside this feature.

## 3. The hybrid sizing model

The engine has six sequential layers. Every layer may reduce size or reject the trade. No downstream layer may increase volume beyond the risk budget established upstream.

### Layer A: Account and contract intelligence

Read live values, not assumptions:

- Balance, equity, free margin, used margin and margin level.
- Account deposit currency and margin mode (netting or hedging).
- Symbol contract size, calculation mode, tick size, tick value, point, digits.
- Broker minimum, maximum, step and directional volume limit.
- Stop and freeze distances, execution mode, trading permissions and current quote.
- Existing positions, active pending orders, protective stops and reserved/unresolved requests.

If any value needed for a monetary risk or margin calculation is missing, inconsistent or non-finite, reject the proposed exposure.

### Layer B: Monetary stop-risk sizing

For a candidate direction:

1. Build the actual executable entry price from the current ask for BUY or bid for SELL.
2. Validate that the protective stop is on the loss side of entry and meets broker stop/freeze constraints.
3. Calculate the one-lot loss from entry to stop in account currency with `OrderCalcProfit()`.
4. Calculate the risk allocation approved for this setup.
5. Raw volume = approved monetary risk / one-lot stop loss.
6. Normalize volume down to the broker's volume step.
7. Recalculate monetary stop loss at the normalized volume.
8. Reject if the normalized volume is below broker minimum or if its projected stop loss exceeds the approved budget.

Leverage is not a lot-size multiplier. It changes margin requirements, not the loss generated by a given volume and stop distance.

### Layer C: Opportunity allocation intelligence

A high-quality opportunity may receive a larger share of the risk already available to the account. The quality model must be evidence-based and use independent dimensions, for example:

- Higher-timeframe directional agreement.
- Confirmed structure and liquidity event.
- Displacement and follow-through quality.
- VWAP and premium/discount location.
- Regime suitability and volatility quality.
- Spread and execution-cost quality.
- Signal confidence and directional separation.
- Freshness of the setup, not repeated ticks from the same signal.
- Expected reward-to-risk after realistic trading costs.
- Existing campaign direction and correlated exposure.

Suggested allocation states:

| State | Evidence condition | Allocation behavior |
|---|---|---|
| Defensive | Mixed evidence, weak follow-through, elevated uncertainty | Use a reduced fraction of the configured base risk |
| Standard | Normal valid setup, core conditions aligned | Use the configured base risk |
| Strong | Multiple independent confirmations, acceptable costs and clean risk state | Allocate a larger share of the remaining approved risk budget |
| Exceptional | Full multi-timeframe, structure, liquidity, regime and execution alignment, with strong net expectancy | May use the highest pre-authorized per-entry allocation, still capped by remaining account risk |

The opportunity score is not permission to invent capacity. It is one input to the adaptive risk budget. The survival policy must calculate the maximum tolerable loss from equity, current drawdown, daily/weekly loss already consumed, open and reserved exposure, gap/slippage stress, correlation and recovery state. A 99/100 signal cannot override an unaffordable minimum lot, unsafe margin, wide spread, invalid stop or unresolved exposure. Any legacy fixed 2.0% check must be migrated into this single policy and removed only after equivalent or stronger tested controls are active.

Avoid counting correlated evidence twice. For example, three indicators derived from the same price series are not three independent confirmations.

### Layer D: Spread, cost and liquidity intelligence

Spread must influence whether a trade is worth taking, not merely whether the requested lot can be opened.

Measure:

- Current spread and rolling median/p90/p95 for that symbol and session.
- Spread relative to ATR and expected target distance.
- Spread plus commission and expected slippage as a fraction of expected gross reward.
- Spread change between signal, sizing and submission.
- Available depth and estimated impact cost where the broker provides reliable market depth.
- Recent fill quality and broker latency.

Rules:

- If spread exceeds the absolute or adaptive symbol/session limit, reject.
- If estimated all-in cost consumes too much of expected reward or expected R, reject.
- If spread widens between sizing and final submission, refresh the quote and recalculate volume and cost.
- If liquidity/impact evidence is unavailable, do not invent depth. Keep the existing conservative no-depth behavior.
- A smaller lot does not automatically make a bad spread acceptable. If the cost-to-reward ratio is poor, reject the trade.

### Layer E: Margin and survival gate

After risk sizing, calculate margin for the exact side, symbol, quote and volume using `OrderCalcMargin()`.

The engine must preserve:

- The selected margin-utilisation profile as a separate policy from stop-risk.
- The configured minimum margin level and broker stop-out buffer.
- Sufficient free margin after the proposed order.
- A reserve for spread widening, slippage, swaps, commission and existing positions.
- Broker volume limits and directional symbol volume limits.

The final approved volume is the smallest volume permitted by stop-risk, account exposure, campaign allocation, margin, spread/impact and broker constraints. Recalculate stop-risk after every volume reduction.

### Layer F: Campaign and multi-position allocation

The account may support one, two, five, seven or more positions when the allocator proves that each additional leg fits the live account-survival envelope, broker limits, margin and campaign controls. There is no arbitrary internal fixed position-count ceiling in the target design.

Position count is an output of the allocation decision, not a target or an operator-imposed arbitrary cap. The engine must not open extra positions merely to reach a count. It must choose the best allocation shape, one larger position or several smaller legs, based on total stop-risk, execution quality, concentration, margin and campaign purpose.

Before every new position or add:

1. Reconcile all open positions and pending orders account-wide.
2. Include unresolved execution reservations until broker reconciliation resolves them.
3. Recalculate risk for every protected open position using actual volume, entry and current stop.
4. Recalculate remaining risk after partial closes and stop modifications.
5. Add the proposed position's stop-risk.
6. Check aggregate account stop-risk, per-entry risk, campaign risk, directional concentration, margin and broker volume limits.
7. Confirm that the new entry has a unique signal/intent ID and is not a duplicate of an existing campaign decision.
8. Persist the risk decision and reservation before submission.
9. Reconcile the actual broker fill and protective stop before counting the new leg as safely established.

A second position may be justified when it is an independently valid setup or a properly controlled continuation add. Five, seven or more positions require the same proof for every leg. Do not split one oversized order into several tickets to evade risk accounting. The allocator may prefer a single larger ticket or multiple legs, but total exposure and execution costs must be equivalent or better.

On hedging accounts, maintain per-ticket and position-identifier attribution. On netting accounts, preserve entry-deal attribution and reconcile the aggregate broker position; never pretend that several campaign legs are independent broker positions when the account nets them together. If the ledger cannot reconstruct the legs after restart, block additions.

## 4. $100 account example

The following is an illustration of the risk arithmetic, not a promise that a particular broker will permit the trade.

Assume:

- Account equity: $100.
- Illustrative base risk allocation: 0.50% per initial setup.
- No legacy fixed percentage is assumed to be the correct survival budget.
- No other open or pending risk.
- A valid stop and complete broker contract metadata.

Then:

- Base risk budget for the first standard setup = $0.50.
- The account-survival policy calculates the live maximum loss budget in account currency. That amount is shared by every open position and pending order, including unresolved reservations. It is never a fresh allowance per position.
- If one lot would lose $50 at the chosen stop, the raw size for a $0.50 risk budget is 0.01 lots.
- If one lot would lose $25 at the same stop, the raw size is 0.02 lots.
- If the broker minimum lot would lose $3 at that stop, reject the trade. Do not force the minimum lot because the account only has $100.
- If a second position is approved, its risk consumes the same remaining $2.00 account budget. The first position's risk is not ignored.
- Five or seven positions are possible only if each position's risk allocation, combined stop-risk, spread cost and margin fit. They are not automatically suitable for a $100 account.

The examples use hypothetical one-lot stop losses to show the calculation. Actual values must come from the broker's symbol contract and the chosen entry/stop prices.

## 5. High-opportunity behavior

When all independent evidence aligns, the engine should be able to allocate more of the permitted risk budget to the best opportunity rather than mechanically opening every trade at the same fraction.

The exceptional path may:

- Prefer one larger position over several weaker correlated entries when that produces cleaner risk and execution.
- Prefer one larger position over several weaker correlated entries when that produces cleaner risk and execution.
- Permit a second or later continuation leg only after a new qualifying signal and favorable campaign state.
- Increase the volume only when the actual stop distance and contract economics still keep monetary loss within budget.
- Decline additional positions when the first position has consumed the available risk or margin capacity.

It must never:

- Increase size after a loss to recover money.
- Average down into a losing campaign.
- Multiply lots solely because confidence is high.
- use leverage as a substitute for risk capacity.
- ignore spread, commission, slippage, gap risk or stop execution uncertainty.
- bypass AFE, account risk, distributed reservation, margin, recovery or broker checks.

## 6. Decision record and dashboard output

Every sizing attempt should produce one auditable `SAxHybridLotDecision` record containing:

- Account equity, balance, free margin, margin level and deposit currency.
- Symbol, direction, quote, spread, stop, stop distance and contract metadata.
- One-lot stop loss in account currency.
- Base risk percentage and money budget.
- Opportunity state, evidence components and allocation factor.
- Existing account risk, remaining risk budget and proposed risk.
- Requested raw volume, broker-normalized volume and final approved volume.
- Estimated margin before and after the order.
- Spread/commission/slippage cost estimate and cost-to-reward ratio.
- Position count, campaign count, margin profile and account margin mode.
- Every applied reduction, cap and rejection reason.
- Unique decision/intent ID and reconciliation status.

Dashboard example:

| Field | Display |
|---|---|
| Account equity | $100.00 |
| Setup quality | STRONG / EXCEPTIONAL / STANDARD |
| Base risk budget | $0.50 |
| Account risk remaining | Calculated live |
| Broker-normalized volume | Calculated live |
| Estimated stop loss | Account currency |
| Spread cost | Account currency and % of expected reward |
| Margin after order | Calculated live |
| Position capacity | Current / dynamically approved capacity |
| Final decision | APPROVE / REDUCE / REJECT |
| Reason | Explicit machine-readable reason |

The dashboard must show the proposed lot and why it was selected. It must never display an attractive lot figure as approved before every final risk and margin gate has passed.

## 7. Implementation sequence

1. Specify and test the adaptive account-survival policy that replaces the legacy fixed 2.0% aggregate and per-entry ceilings. It must define monetary loss budgets, drawdown response, gap/slippage stress, correlation/concentration, daily/weekly loss consumption and fail-closed conditions. Do not remove legacy guards until replacement controls pass.
2. Define one pure hybrid allocation policy that receives account state, opportunity evidence, spread-cost state, AFE state, open and reserved exposure, and the survival-policy output. It must not send orders.
3. Add deterministic unit/reference tests for account sizes, stop distances, symbol contract differences, minimum lot rejection, volume-step rounding, spread shocks, cost-to-reward rejection, margin reduction and high-opportunity allocation.
4. Integrate one final sizing authority into the existing entry funnel. Do not add a competing lot calculator or stack independent lot multipliers.
5. Add campaign allocation and durable multi-position reservations. Reuse the existing account risk mutex/coordinator and lifecycle registries where appropriate.
6. Replace the constructor's one-position defaults with allocator-selected capacity only after netting/hedging recovery, multiple concurrent positions, partial fills, partial closes, stop changes and concurrent reservation tests pass. The target is no arbitrary software count ceiling, not unbounded exposure.
7. Add dashboard and journal visibility for every sizing decision.
8. Keep execution in ANALYSIS_ONLY while source tests, MetaEditor compilation, Strategy Tester and controlled broker demo tests are completed.

## 8. Acceptance tests

- $100 equity and a valid one-lot stop loss of $50 produce 0.01 lots at a $0.50 budget, subject to broker volume grid and all other gates.
- $100 equity and a valid one-lot stop loss of $25 produce 0.02 lots at a $0.50 budget, subject to broker volume grid and all other gates.
- If broker minimum volume exceeds the monetary risk budget, return zero lots.
- If the same entry/stop has different contract economics on another symbol, the resulting lot size changes correctly.
- Wider stop distance reduces volume; tighter valid stop distance may increase volume, subject to stop-level and volatility rules.
- Higher leverage cannot increase stop-risk-sized volume by itself.
- Strong/exceptional opportunities can receive more risk only when the adaptive survival policy approves the monetary budget; legacy fixed ceilings must not silently remain as hidden caps after migration.
- A wide spread or poor all-in cost ratio blocks the trade even if margin is plentiful.
- Margin pressure reduces volume only if the resulting volume remains within the monetary risk budget; otherwise reject.
- Two positions share the same account-wide remaining risk budget.
- Any number of positions selected by the allocator cannot bypass account survival, margin, campaign, symbol or broker limits.
- Reused signal IDs, duplicate orders, unresolved requests and unprotected positions block additional exposure.
- Netting and hedging accounts pass separate deterministic campaign/recovery tests.
- AFE and Account Flip remain independent risk-down-only controls unless explicitly redesigned and separately approved; drawdown/survival policy is the authority that can reduce or block risk.
- ANALYSIS_ONLY reaches no order submission path.
- No existing stop, lifecycle, restart-recovery or risk invariant regresses.

## 9. Evidence required before enabling it

- Python/reference sizing and campaign tests.
- Static safety and MQL5 source-contract tests.
- Native MetaEditor compile with zero errors and a reviewed warning report.
- Strategy Tester coverage for small and larger account sizes, different symbol contract specifications and spread regimes.
- Demo tests on the intended broker, including netting/hedging mode as applicable.
- Multi-position stress at 1, 2, 5, 7 and allocator-selected higher counts where broker limits and controlled test conditions permit.
- Restart/recovery proof, exact deal/position reconciliation and protective-stop verification.
- Before/after risk, drawdown, margin, slippage and execution-cost comparison.

Until these gates pass, this is a design specification. The EA has not yet earned permission to increase position counts or activate new aggressive sizing behavior.

## 10. Verified live-source call graph and implementation gap

The live entry path was inspected in `AutopsyX_FlipDemon_Extreme.mq5` and the current `RiskEngine.mqh`, `AccountRiskCalculator.mqh`, `MarginGuard.mqh` and `MarketData.mqh` sources.

### What is already live

1. The EA builds the final stop before sizing and calls `g_risk.CalculateLotSize(g_md,intendedPrice,slPrice,dir,sizingDecision)`.
2. `CRiskEngine` currently defaults to 1.0% base risk and clamps its configured maximum to 2.0%. Its sizing method uses `OrderCalcProfit()` for one-lot and normalized-volume stop loss, then rounds down through broker volume metadata. This fixed ceiling is a migration target, not an approved permanent restriction.
3. The entry path independently recalculates projected stop loss and rejects a volume above `g_risk.RiskPercent()`.
4. The Adaptive Flip Engine and Account Flip Engine are combined with `MathMin()` and can only reduce the calculated lots.
5. Order-book impact-cost sizing can reduce volume when valid depth is available.
6. `CMarginGuard::FitVolumeToFreeMargin()` can reduce volume using broker-specific `OrderCalcMargin()` checks. A minimum lot that exceeds the margin budget is rejected.
7. A fresh quote, broker symbol preflight, final margin preflight, expected-value check, execution-eligibility check, account-risk mutex and account-wide risk scan precede submission.
8. `CAccountRiskCalculator` calculates account-currency downside risk for broker-visible positions and remaining pending volume. Unknown or unprotected exposure fails closed.
9. `CMarketData::NormalizeVolume()` rounds down to the broker volume step and refuses a raw size below the broker minimum.

### What is not yet live

- `DynamicPositionSizing.mqh` is a dormant, size-down-only research module. It is not the live sizing authority and must not be wired as a second competing lot calculator.
- The live sizing path has no evidence-backed opportunity allocator or adaptive account-survival budget. It cannot yet safely allocate above the configured base risk, and the legacy 2.0% per-entry/account-wide checks must be replaced coherently rather than bypassed.
- The current pre-AFE stop-risk recheck and final `g_accountRisk.Evaluate()` call use `g_risk.RiskPercent()`. If an opportunity allocation is introduced, the exact approved risk percentage must travel through both checks and the persisted decision. A different value at either gate would create inconsistent authority.
- The RiskEngine constructor defaults to one open position and one per symbol, although `Configure()` can set these software ceilings to zero. The target design removes arbitrary fixed count ceilings and makes capacity a live allocator output after multi-position lifecycle and campaign reservations are proven in both hedging and netting modes.
- The existing sizing decision records the base calculation. It does not yet represent the final post-AFE, impact-cost, margin and account-risk disposition as one complete immutable decision record.

### Required implementation sequence

1. Define the adaptive survival policy as the sole authority for the maximum account and per-entry monetary loss budgets. Its inputs must include equity, balance, current and peak drawdown, realized daily/weekly loss, open-position and pending-order risk, unresolved reservations, correlated exposure, stress loss and broker/account mode. The policy must fail closed on incomplete state.
2. Add opportunity evidence and the policy-approved monetary risk allocation to the existing `CRiskEngine` sizing contract. Do not create a second live lot calculator. Base risk becomes a starting preference, not a hard ceiling. Missing or contradictory evidence receives no uplift; exceptional evidence may receive more only when the survival policy explicitly authorizes it.
3. Derive opportunity quality from independent evidence already available at the live call site. Correlated indicators must not be counted as separate confirmations. Spread, cost, stop validity, drawdown state and margin remain independent vetoes.
4. Store the approved percentage and monetary budget in the sizing decision. Pass that same approved percentage to the subsequent stop-risk recheck and `g_accountRisk.Evaluate()`.
5. Recalculate actual stop-risk after every size reduction, using the final executable quote and stop. The account-wide calculator remains the final authority for aggregate exposure.
6. Preserve AFE and Account Flip as size-down-only controls. Their multipliers may never be inverted or used to increase the opportunity allocation.
7. Add deterministic tests for $100 and larger equity values, different contract economics, minimum-lot rejection, non-decimal volume steps, spread widening, margin reduction, simultaneous reservations, adaptive survival-budget transitions, drawdown states, stress scenarios and aggregate risk exhaustion.
8. Only after campaign attribution, atomic reservations, restart recovery and broker account-mode tests pass may the allocator-controlled capacity be enabled beyond the current one-position default. Do not replace the old fixed ceiling with a new arbitrary operator count cap.

**Current implementation status:** broker-aware base sizing and multiple safety gates are live. The opportunity allocator, adaptive survival-budget authority, unified final sizing decision and allocator-controlled multi-position capacity are not implemented. The source still contains fixed 2.0% risk ceilings and one-position constructor defaults. This document update changes specification only. It does not change production trading behavior.


## 11. Adaptive survival budget and dynamic capacity contract

This section defines the next implementation boundary. It deliberately does not prescribe a universal risk percentage, fixed lot ceiling or fixed position count. Those values must not be smuggled back into code as hidden constants.

### 11.1 Risk budget authority

The allocator must calculate a monetary loss budget before it calculates lots. Let:

- `E`: current account equity in deposit currency.
- `P`: the active risk-policy allocation, expressed as a monetary loss budget derived from the selected account risk profile and the approved risk-of-ruin/drawdown policy.
- `D`: remaining loss allowance before the configured account drawdown stop is reached.
- `d`: remaining daily loss allowance.
- `w`: remaining weekly loss allowance.
- `S`: remaining stressed-loss capacity after gap, slippage, spread expansion and stop-execution uncertainty.
- `C`: remaining concentration/correlation allowance across the account's open and proposed exposures.
- `O`: current stressed stop-loss exposure from open positions, pending orders and unresolved execution reservations.

The maximum new aggregate exposure budget is:

`B_new = max(0, min(P, D, d, w, S, C) - O)`

All terms must be measured in the account deposit currency, use the same stress assumptions and be calculated from a reconciled account snapshot. If any required term is unknown, stale or non-finite, the result is zero and new exposure is blocked.

The policy must not treat a high signal score as a substitute for `P`, nor allow a profitable position's unrealized gain to erase known downside exposure unless the approved policy explicitly and conservatively accounts for it.

### 11.2 Per-opportunity allocation

For each distinct opportunity, the allocator computes an evidence-weighted share of `B_new`. Evidence includes setup quality, independent confirmations, expected net reward after costs, regime suitability, freshness, campaign state and execution quality.

The output is a monetary amount, not a lot multiplier. Convert that amount to volume only through the broker-aware `OrderCalcProfit()` path. AFE, Account Flip, impact-cost, margin and final account-risk checks may reduce the approved amount or reject it. No later stage may silently increase it.

If multiple opportunities compete for the same budget, rank them by expected net utility after execution cost and portfolio correlation. Reserve budget atomically for the selected intent. Do not allow two concurrent decisions to spend the same remaining budget.

### 11.3 Dynamic position capacity

Position capacity is the largest number of distinct, valid campaign legs that can be admitted while all of the following remain true:

- Each leg has a unique intent and a valid protective stop.
- The combined stressed loss remains within `B_new` and the full account survival envelope.
- Broker symbol and directional volume limits are respected.
- Margin remains above the broker stop-out buffer and the selected account margin policy.
- Correlated and same-direction concentration remains within the risk policy.
- Campaign lifecycle, netting/hedging attribution, partial-fill handling and restart recovery are healthy.
- Every pending request or ambiguous broker outcome remains reserved until reconciled.

The allocator stops adding legs when the next candidate fails any condition. It does not stop because a hard-coded count such as one, five or seven has been reached. It also does not pursue a count target.

### 11.4 Survival-policy controls and governance

The risk profile must be explicit and auditable. It must define the tolerated drawdown path, loss-of-capital constraints, daily/weekly stops, stress assumptions, concentration treatment and risk-of-ruin objective. These are account-protection policy inputs, not lot-size settings.

A user-selected margin-utilisation profile is separate from the stop-risk budget. Full margin availability does not mean full stop-risk permission. Likewise, a small margin requirement does not make a high-loss trade safe.

Any future change to the risk profile must be versioned, journaled and visible in the decision record. The engine must record the policy version and all inputs used for each allocation so a historical decision can be reproduced.

### 11.5 Required proof before legacy ceilings are removed

The fixed 2.0% aggregate and per-entry guards may be removed only in the same controlled change that introduces the adaptive survival authority, and only after tests prove:

1. The new monetary budget is at least as protective as the legacy checks for all baseline scenarios.
2. It tightens automatically as drawdown, daily/weekly loss, stressed exposure or concentration deteriorates.
3. It cannot be increased by repeated signals, duplicated intents, restart, partial fill, partial close or callback reordering.
4. Concurrent proposals cannot reserve the same risk capacity.
5. Missing account data, unknown positions, missing stops, failed calculations and stale recovery state produce zero new budget.
6. The final submitted volume and confirmed broker exposure reconcile to the approved decision.
7. Property-based tests cover small and large equity values, varied contract specifications, extreme stop distances, volume steps, margin modes and broker limits.

Until these proofs pass, the legacy guards stay active. This is a migration requirement, not an endorsement of their permanent fixed values.

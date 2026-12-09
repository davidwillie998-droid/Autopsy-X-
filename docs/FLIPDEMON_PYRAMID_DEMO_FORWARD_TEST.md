# FlipDemon Extreme HFT: Controlled Demo Validation Protocol

## Scope and current implementation boundary

This protocol covers the standalone MQL5 Expert Advisor at
`MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5`.

The EA's execution mode defaults to `AX_EXEC_ANALYSIS_ONLY`. Keep that default
for startup, source review, candidate observation and all non-broker validation.
Broker execution requires an explicit mode change and the independent execution
and risk gates. This protocol does not authorize real-account trading.

The current source has ticket-specific hedging lifecycle, virtual-exit,
break-even, signal-exit, registration and recovery components. The multi-position
tick path currently handles multi-leg exits and pauses the legacy single-position
orchestration. The campaign pyramid candidate evaluator remains in the legacy
single-position path. Therefore, campaign-grouped multi-ticket pyramid execution
is **not yet validated or enabled by this protocol**. Do not bypass that boundary.

## Risk and position policy

- Lot sizing uses adaptive monetary risk and account-survival capacity.
- Every proposed order must pass a fresh account-wide exposure scan, outstanding
  reservation accounting, broker margin checks and the distributed risk
  coordinator.
- There is no fixed 2% account-wide stop-risk ceiling in this specification.
- There is no EA-imposed maximum open-position count or arbitrary campaign tier
  count. Broker volume, margin, stop-risk capacity, execution quality, symbol
  contract rules and campaign validity remain mandatory constraints.
- A failed, stale, unknown or ambiguous risk/execution state fails closed.
- No averaging down.
- No partial-profit closing and no trailing-stop management.
- Campaign exits close the full remaining position volume. Manual broker-side
  closing remains permitted and must be reconciled from broker history.

Adaptive risk does not mean unlimited risk. The EA must reject an addition when
the current account-survival capacity, margin headroom, protective-stop evidence,
broker volume contract or reservation state cannot support it.

## Stage 0: source and compiler validation

1. Check out the intended continuation branch and record its exact commit SHA.
2. Run the repository's static safety workflow and all relevant Python/Node tests.
3. Compile the EA in the native MetaEditor build used for the target MT5 terminal.
4. Record compiler build, complete compiler output, include paths and warnings.
5. Resolve every compiler error and warning before attaching the EA.

Pass criteria:
- Static checks and relevant regression tests pass.
- Native MetaEditor reports zero errors and zero warnings.
- No test result is represented as a native MQL5 compile.

## Stage 1: startup and analysis-only observation

Use a dedicated demo account. Record broker server, account type, margin mode,
account currency, symbol contract size, tick size/value, volume minimum, maximum
and step, stop/freeze levels and supported filling modes.

1. Attach with `InpExecutionMode=AX_EXEC_ANALYSIS_ONLY`.
2. Confirm the account and symbol preflight completes.
3. Confirm position-state, virtual-exit, campaign and distributed-risk
   persistence initialize and recover without corruption.
4. Confirm the current account exposure snapshot is known.
5. Observe candidate decisions without sending orders.

Pass criteria:
- No broker order is sent in analysis-only mode.
- All active positions have exact ticket/identifier ownership.
- Every managed leg has valid protective-stop or explicitly supported virtual
  exit state.
- Unknown exposure, unresolved action locks or failed recovery keep execution
  blocked.

## Stage 2: single-position demo execution

This stage is limited to the execution path that is actually wired and tested.
Do not use it as evidence for multi-ticket campaign coordination.

Before enabling demo execution, confirm:
- Native compile is clean.
- Analysis-only observation is complete.
- The account is confirmed as DEMO by the terminal.
- The distributed risk service is reachable and reconciled.
- Broker margin, stop distance, volume and filling constraints pass.
- A fresh adaptive survival-capacity calculation approves the proposed order.
- The local execution mutex and durable reservation/uncertainty journal are
  functioning.

For each attempted order, record the decision snapshot, proposed volume,
protective stop, existing and proposed monetary risk, reserved risk, margin
projection, broker retcode, exact order/deal identity, fill price, slippage,
latency and post-fill reconciliation result.

Any ambiguous submission remains quarantined until exact broker reconciliation.
Never blindly retry an uncertain order.

## Stage 3: multi-ticket campaign validation

This stage must remain blocked until the grouped evaluator is implemented and
regression-tested. Required implementation evidence:

- Group live positions by persisted parent `campaignId`, not by direction alone.
- Compute combined floating P&L, including swap, across the complete campaign.
- Reconstruct campaign tier history from broker-confirmed entry orders, treating
  partial fills of one order as one tier.
- Select a valid parent leg deterministically and verify its ticket,
  position identifier, direction, protective stop and durable state.
- Persist a campaign-wide completed-H1-bar decision guard before any broker
  request. The guard must survive terminal restart and must not permit two legs
  of the same campaign to trigger duplicate additions.
- Evaluate independent campaigns separately, including opposite directions.
- Re-run fresh adaptive account-survival and aggregate exposure checks for each
  proposed add, including distributed reservations.
- Preserve uncertain-outcome quarantine, post-fill reconciliation and
  fail-closed behaviour.
- Keep analysis-only as the default and keep execution opt-in.

Required regression scenarios:
- Combined campaign P&L across two or more tickets.
- Tier reconstruction across multiple positions and multi-fill orders.
- One add at most per campaign per completed H1 bar, including restart.
- Independent campaigns and opposite directions.
- Parent-leg disappearance or ticket replacement.
- Partial/uncertain broker outcomes and recovery.
- Aggregate risk approval, reservation conflicts and post-fill reconciliation.
- Full-volume exit behaviour and manual close reconciliation.

## Stage 4: controlled demo and execution-quality evidence

Only after Stage 3 passes its source, regression and native compile gates may
multi-ticket campaign execution be considered for a controlled demo test.

Capture:
- UTC timestamp, broker server, account mode and symbol.
- Campaign ID, position identifiers, tickets and direction for every leg.
- Completed H1 decision bar and the durable guard state.
- Per-leg volume, stop, floating P&L and swap.
- Combined campaign P&L and reconstructed tier history.
- Equity, free margin, margin level, existing exposure, proposed risk and
  outstanding reservations.
- Requested and broker-confirmed volume, order/deal tickets and retcodes.
- Request-to-confirmation latency, slippage, requotes, rejections and timeouts.
- Restart recovery and exact reconciliation outcomes.

Report observed throughput and latency distributions from recorded broker events.
Do not describe the EA as HFT-validated from source-level tests or simulated
timestamps alone.

## Evidence boundary

Static tests validate source contracts. They do not compile MQL5, simulate a
broker's matching engine, establish fill quality or demonstrate profitability.

Native MetaEditor compilation, MT5 Strategy Tester runs and connected demo
broker evidence must be reported separately, with the build, settings, symbol,
date range, logs and result artifacts. Until those artifacts exist, mark the
corresponding validation stage **NOT RUN**, not passed.

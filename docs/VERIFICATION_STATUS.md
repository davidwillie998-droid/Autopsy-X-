# Verification Status

**Last updated:** 2026-12-19  
**Reviewed branch:** `claude/autopsy-flipdemon-extreme-l4ei3d`  
**Reviewed source head:** `027fcc2896f1d09ecf5388e4060560f45d4d3e3b`

This page distinguishes static repository evidence from execution in MetaTrader 5.

## Current verification

| Verification layer | Status | Evidence |
|---|---|---|
| Repository static safety | PASS on preceding revisions; latest pending | Run #2908 passed on `c3aacaa`; run #2909 passed on `04578ac`; run #2910 is pending on the reviewed head `027fcc2`. |
| Python and source-contract tests | PASS on preceding revision | Run #2909 passed, including schema-five serializer-width and pre-send benchmark source contracts. Run #2910 adds the safety-verifier check. These tests do not execute MQL5. |
| Native MetaEditor compilation | NOT VERIFIED | No native compiler result was retrieved for this review. Zero errors and warnings are not established. |
| MT5 Strategy Tester | NOT VERIFIED | No end-to-end EA Strategy Tester report was retrieved. |
| Demo forward testing | NOT VERIFIED | No broker demo evidence was retrieved for this review. |
| Live validation | NOT VERIFIED | No live-money validation is claimed. |

Earlier runs #2894 and #2900 through #2907 failed during earlier source/test revisions. Runs #2908 and #2909 passed after the identified contract mismatches were corrected. Run #2910 remains pending at this update.

## Six open engineering gates

1. **Execution evidence:** the async portfolio route now persists the executable-side quote, opposite quote, point size and millisecond timestamp before dispatch. Next, calculate and persist slippage against each confirmed deal, extend calibration to all configured symbols, cover the synchronous chart route, and test restart replay.
2. **Symbol calibration:** build durable symbol-keyed execution calibration from confirmed, benchmarked fills. Never transfer chart-symbol observations to an off-chart instrument.
3. **Survival intelligence:** complete account-wide monetary stress and concentration valuation across positions, pending orders, reservations and proposed exposure. Unknown or stale evidence blocks new LIVE exposure.
4. **Campaign lifecycle:** prove independent multi-symbol operation for hedging and netting accounts, including broker partial fills, netting reversals, close events and restart recovery.
5. **Strategy verification:** trace each claimed strategy module through its actual decision path. Presence in source is not sufficient.
6. **Native validation:** compile in MetaEditor with zero errors and warnings, run MT5 Strategy Tester scenarios, then complete broker demo forward tests.

## Safety interpretation

- Static CI passing is not an MQL5 compile.
- Python tests are not an MT5 Strategy Tester run.
- A queued asynchronous request is not a confirmed fill.
- A confirmed deal is not proof that the intended protective stop is retained.
- A source-level restart-recovery path is not proof of successful recovery after terminal restart.
- No profitability, production-readiness or live-safety claim is made.

## Policy constraints retained

- Keep `ANALYSIS_ONLY` as the default.
- Do not introduce a fixed 2% risk ceiling or arbitrary position-count restriction.
- Keep adaptive lot sizing tied to measured monetary exposure and verified capacity.
- Do not add discretionary break-even, trailing-stop or partial-profit exit behavior.
- Preserve broker-confirmed partial-fill accounting and exact campaign/position ownership.
- Protective management and exits for existing exposure must remain available when fresh entries are locked.

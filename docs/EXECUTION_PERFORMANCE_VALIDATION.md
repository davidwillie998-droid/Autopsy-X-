# AUTOPSY X Execution Performance Evidence Standard

**Status:** Evidence specification  
**Applies to:** AUTOPSY X FlipDemon Extreme MT5  
**Default classification:** HFT UNVERIFIED  
**Authority:** This document defines what must be measured before a performance label can be earned. It does not certify the current EA.

## 1. Purpose and evidence rule

Build an auditable performance case for market-data handling, decision speed, broker interaction, execution quality, multi-position load and infrastructure stability.

A performance claim is valid only when another reviewer can reproduce the test conditions, inspect the raw records, recalculate the reported statistics and trace every broker outcome to its originating request. Screenshots, averages, isolated fast fills, backtests and source-level CI are not substitutes for broker-observed execution evidence.

All profiling is observational. Telemetry must not change signal scores, position sizing, order routing, retries, stops, trade permissions or risk limits. If instrumentation affects execution timing materially, measure and disclose the overhead.

The label is environment-scoped. Results apply only to the tested EA commit, terminal build, broker server, account type, VPS/network route, symbols, sessions and test conditions. A result on one broker or symbol does not establish the same performance elsewhere.

## 2. Ten independent evidence pillars

Each pillar receives one status: **PASS**, **FAIL**, or **INCOMPLETE**. No weighted average may hide a failed critical pillar.

| # | Evidence pillar | Required measurements | Required proof |
|---|---|---|---|
| 1 | Market-data ingestion and freshness | Tick arrival-to-acceptance delay, tick processing duration, stale/out-of-order tick count, duplicate handling, snapshot age at decision time | Timestamped tick-processing events, sequence checks and sample distributions |
| 2 | Decision-engine latency | Primary scorer duration, complete score/blend duration, decision-to-action-ready duration, per-stage and total p50/p95/p99/max | Correlated decision IDs and monotonic-clock stage markers |
| 3 | End-to-end terminal workload | OnTick duration, OnTimer duration, event-queue backlog, handler overlap/contention indicators, CPU load where observable | Tick and timer samples under idle, normal and stressed conditions |
| 4 | Broker request round-trip | Time immediately before the synchronous Buy/Sell request to the moment the call returns, split by retcode and request type | Per-request start/end markers, request ID, retcode and sample distribution |
| 5 | Broker acknowledgement and callback correlation | Request submission to matching transaction callback observed locally; missing, duplicate, late and unmatched callbacks | Exact request/order/deal correlation, not approximate timestamp matching |
| 6 | Fill and protection lifecycle | Request return to first confirmed deal, final fill completion, partial-fill duration, confirmed fill to verified SL/TP protection | Broker history/deal records and verified position protection state |
| 7 | Execution reliability | Definitive rejection, requote, cancellation, expiry, timeout/connection ambiguity, unresolved request, duplicate or conflicting outcome rates | Complete request ledger with denominators and broker retcode mapping |
| 8 | Price quality and spread resilience | Signed and absolute slippage, spread at decision/request/fill, spread-normalized slippage, fill quality by volatility and spread regime | Requested benchmark definition, deal price, bid/ask snapshot and regime labels |
| 9 | Concurrent-position throughput and recovery | Requests/sec, confirmed deal slices/sec, completed positions/hour, latency under 1/2/4/8 positions, queue growth, restart recovery duration and correctness | Controlled load runs, position/deal ledger, restart evidence and invariant checks |
| 10 | Infrastructure and evidence integrity | Terminal ping, CPU, RAM, VPS region, broker server, route changes, disconnects, clock source, telemetry loss and journal persistence | Run manifest, raw logs, terminal/environment records and integrity hashes |

### Interpretation boundaries

- Tick ingestion duration is not the same as market-data age. Report both where measurable.
- Decision latency ends only when the final blended decision is available. Primary scorer time alone is not the full decision pipeline.
- Synchronous CTrade duration is a **client-observed request round trip**. It includes terminal, network, broker and server work. It is not pure network latency, one-way latency or exchange matching-engine latency.
- A local OnTradeTransaction callback timestamp is not a broker server timestamp. Callback delay is valid only when the callback is reliably matched to the exact request/order.
- Confirmed deal slices, unique order requests and completed positions are different units. Never merge their throughput figures.
- A confirmed fill does not prove protective stops were retained. Protection requires a separate broker-state verification.
- MT5 retail execution evidence cannot, by itself, establish exchange-colocation or institutional HFT infrastructure.

## 3. Clock, event and correlation contract

Use a monotonic terminal clock such as `GetMicrosecondCount()` for elapsed durations. Capture wall-clock time separately for run context and broker-history reconciliation. Never subtract a broker wall-clock timestamp from a terminal-local timestamp to infer elapsed time.

Every event record should carry, where applicable:

- Run ID and unique event sequence.
- EA commit SHA, build/configuration fingerprint and terminal build.
- Local monotonic timestamp and unit.
- Event type and stage name.
- Decision ID and intent ID.
- Request ID, order ticket, deal ticket and position identifier.
- Symbol, direction, requested volume and filled volume.
- Bid, ask, spread and symbol point/digits at the relevant observation.
- Broker retcode and normalized outcome class.
- Account margin mode and execution mode.
- Telemetry queue depth/drop counter at the time of capture.

Correlation must be identity-based wherever possible. Do not correlate unrelated events merely because their timestamps are close. Preserve unmatched records as unmatched; do not silently discard them.

### Minimum event boundaries

1. Tick accepted.
2. Market snapshot ready.
3. Scorer started.
4. Final blended decision ready.
5. Execution intent created.
6. Broker request call started.
7. Broker request call returned.
8. Matching transaction callback received.
9. First confirmed deal observed.
10. Final fill state reconciled.
11. Protective SL/TP state verified.
12. Position fully closed and reconciled.

The implementation must record which boundaries are actually available. Missing instrumentation is **INCOMPLETE**, not zero latency.

## 4. Outcome definitions and denominators

Count each unique submitted order request once in the request denominator. Count deal slices separately. Report the full request population, including unresolved outcomes.

- **Accepted:** broker response indicates placed, done or done-partial.
- **Confirmed fill:** one or more unique broker entry deals are reconciled to the exact order.
- **Definitive rejection:** a negative broker response that establishes the request was rejected.
- **Requote:** explicit requote outcome. Report separately and also within the definitive-rejection population if the broker response is a rejection.
- **Ambiguous transport outcome:** timeout, connection loss or uncertain response where acceptance cannot safely be inferred. Keep unresolved until broker state is reconciled.
- **Cancelled/expired:** terminal order state without a confirmed fill.
- **Partial fill:** confirmed volume below requested volume at the observation boundary. One order can produce multiple deal slices.
- **Protection failure:** confirmed position lacks the required broker-retained protective stop, or protection cannot be verified within the predeclared timeout.
- **Duplicate/conflicting outcome:** multiple incompatible terminal interpretations for the same request. This is a critical data-integrity failure.

Publish these rates with counts and denominators:

- Definitive rejection rate = definitive rejected requests / resolved requests.
- Requote rate = requoted requests / resolved requests.
- Fill rate = requests with confirmed entry volume / resolved requests.
- Ambiguous rate = ambiguous requests / all submitted requests.
- Protection failure rate = protection failures / confirmed filled positions.
- Unmatched callback rate = unmatched callbacks / callbacks received, with missing callbacks also reported against submitted requests.

Show raw counts beside every percentage. Include 95% confidence intervals for rates. For zero observed failures, do not report a true zero-risk claim; show the sample size and an appropriate upper confidence bound. Keep ambiguous outcomes visible instead of excluding them to improve rates.

## 5. Statistical reporting standard

For every duration metric report:

- Sample count.
- p50, p90, p95, p99 and maximum.
- Minimum as diagnostic only, never as the headline result.
- Mean and standard deviation as supplementary context.
- Outlier count and the predeclared outlier policy.
- Histogram or bucket distribution.
- Results split by symbol, session, spread regime, request type and position-load tier where applicable.

Use the same percentile calculation method for baseline and candidate runs. State the method and version in the report. Do not remove slow observations unless a documented data-corruption rule justifies exclusion. Publish excluded-row counts and reasons.

### Minimum sample guidance

These are evidence floors, not claims that a broker will generate enough activity in a short run:

| Population | Minimum for a provisional result | Preferred evidence |
|---|---:|---:|
| Tick/market-data events per condition | 10,000 | 50,000+ |
| Decision cycles per condition | 5,000 | 20,000+ |
| Full tick-handler samples per condition | 10,000 | 50,000+ |
| Broker requests per broker-symbol-session test cell | 200 | 1,000+ |
| Filled positions for slippage analysis per regime | 100 | 500+ |
| Repeated independent test runs | 3 | 5+ |

A sample below the provisional floor is exploratory and must be labelled accordingly. Do not manufacture sample volume by flooding the broker or bypassing risk controls. Where safe demo activity cannot meet a floor, report the shortfall and leave that pillar incomplete.

## 6. Controlled test matrix

Test each supported instrument separately before combined-symbol runs:

- XAUUSD.
- GBPJPY.
- Deriv Volatility 75, only where the broker exposes the instrument and MT5 trade mode permits it.

For each symbol, record the broker's actual contract settings, tick size/value, volume limits/step, stops/freeze levels, execution mode, trading hours and margin rules.

### Position-load tiers

1. One managed position.
2. Two simultaneous managed positions.
3. Four simultaneous managed positions.
4. Eight simultaneous managed positions, only when broker/account limits and risk controls permit.

Do not force a tier by disabling safeguards. Use controlled, small demo exposure. Do not send artificial request floods.

### Market-condition tiers

- Normal spread.
- Elevated spread.
- Abrupt spread widening.
- Quiet session.
- Busy session.
- Volatility expansion.
- Volatility contraction.
- Disconnection/reconnection where safely testable.

Capture spread at decision, request and fill. A label such as "high spread" must be based on a predeclared symbol-specific threshold or percentile, not a subjective post-test description.

### Lifecycle and recovery cases

- Entry and full close.
- Partial fill followed by completion.
- Partial close and remaining-volume management.
- Protective-stop placement and modification.
- Rejected request.
- Ambiguous request followed by broker-state reconciliation.
- Multiple concurrent positions with independent outcomes.
- Terminal restart with open managed positions and unresolved journal records.

A recovery run passes only when the position, deal, partial-close and full-close ledgers reconcile without duplicate finalization, lost protection or one unresolved campaign starving independent campaigns.

## 7. Infrastructure manifest

Every run must include:

- Broker legal name, server name and account type (demo/live).
- Account margin mode: netting or hedging.
- VPS provider, region, operating system and allocated CPU/RAM/storage.
- MT5 terminal build and connection/ping readings.
- Network route observations and any route or connectivity changes.
- EA commit SHA, compiled binary identity and input/configuration fingerprint.
- Symbol and exact contract properties.
- Start/end UTC timestamps, local session label and test duration.
- Execution mode and risk settings.
- Background workload and resource utilization observations.
- Any terminal restart, reconnect, maintenance event or broker incident.

Terminal ping is an observation of the terminal's reported connection metric. It is not a substitute for request round-trip timing. Do not claim one-way network latency without synchronized measurement endpoints and a valid clock methodology.

## 8. Raw evidence package and independent replay

Each completed run must preserve:

1. Immutable raw event CSV or equivalent append-only records.
2. Run manifest with environment and configuration.
3. Broker order/deal history export for the same interval.
4. Summary report with formulas, counts and percentile method.
5. Queue overflow, dropped-event and journal-persistence counters.
6. Test procedure and deviations.
7. EA source commit and compiled binary fingerprint.
8. Integrity hashes for every evidence artifact.

A second reviewer must be able to load the raw records and reproduce the published counts, rates and percentile tables. Summary screenshots alone are insufficient.

### Evidence validity failures

Mark the affected run **INVALID** if any of these occur:

- Event queue overflow or unexplained telemetry drops.
- Missing or non-monotonic local timing sequence.
- Duplicate event IDs or unresolved identity collisions.
- Unmatched request/order/deal records beyond the declared tolerance.
- Journal corruption or failed persistence.
- Broker history does not reconcile with the EA's execution ledger.
- Configuration or EA binary cannot be tied to the recorded commit.
- Test conditions materially differ from the baseline without disclosure.

Do not repair raw evidence silently. Preserve the original, document the correction and regenerate the derived report.

## 9. Baseline versus candidate acceptance

Compare a candidate against a baseline using the same broker, server, account type, symbol, session, position-load tier, spread regime, terminal build and test procedure. Interleave or randomize baseline/candidate run order where practical to reduce time-of-day bias.

Before testing, declare:

- The primary latency metric for the change.
- The acceptable p95 and p99 regression limits.
- The maximum permitted increase in rejection, requote, ambiguity and slippage rates.
- The required sample sizes.
- The safety and lifecycle invariants that must remain unchanged.

A performance improvement is accepted only when the predeclared primary metric improves beyond measurement noise, confidence intervals and repeat runs support the result, and no critical reliability or risk measure regresses. If the evidence is inconclusive, report **NO DEMONSTRATED IMPROVEMENT**.

Never optimize only the mean while p99 worsens. Never claim a faster EA by comparing different brokers, sessions, symbols, spread conditions or request populations.

## 10. Evidence-gated classification

The dashboard and reports must use these exact states:

- **HFT UNVERIFIED:** default state; one or more mandatory pillars are incomplete or invalid.
- **HFT VALIDATION IN PROGRESS:** valid evidence collection is underway, but all gates have not passed.
- **HFT PERFORMANCE VERIFIED, ENVIRONMENT-SCOPED:** all ten pillars pass for the explicitly named broker/server, account type, VPS route, terminal build, EA commit, symbols, sessions and load tiers.
- **HFT PERFORMANCE FAILED:** a critical pillar fails or a safety, protection, recovery or data-integrity invariant is breached.

A weighted score must never upgrade an incomplete or failed pillar to verified. A code-review pass, Python test pass, static safety audit, Strategy Tester report or attractive latency sample cannot independently earn the verified state.

Even the verified state is a scoped MT5 execution-performance result. It is not an exchange certification, a guarantee of profitability, proof of institutional colocation, or proof of true exchange-grade HFT capability.

## 11. Current evidence boundary

The EA has existing local tick and order-call profiling, execution-quality journaling, broker-retcode observation and confirmed entry-deal throughput telemetry. Existing order-call timing spans more than the synchronous broker request and must not be represented as a pure request round trip.

The ten-pillar standard above is a specification, not proof that all ten measurement streams are implemented. Stage-level market-data and decision timings, exact request/callback correlation, complete raw evidence replay and controlled multi-position benchmark results must be demonstrated before the corresponding pillars can pass.

Source-level CI and MQL5 hygiene are separate evidence categories. Native MetaEditor compilation, controlled MT5 runtime tests, broker demo execution and live performance are not established by this document or by source-level tests.

**Current classification remains: HFT UNVERIFIED.**

# AUTOPSY X Execution Performance Validation

## Purpose

Establish repeatable, broker-specific evidence for execution speed, reliability and load tolerance. This document defines measurement boundaries and test conditions. It does not claim that the EA currently meets high-frequency trading (HFT) standards.

All measurements are observational. Performance telemetry must not alter signal scores, sizing, order routing, retries, stops or risk permissions.

## Measurement contract

Every duration must identify its clock, start event, end event, unit and sample population. Use a monotonic terminal clock such as `GetMicrosecondCount()` for elapsed durations. Do not subtract broker wall-clock timestamps from terminal-local timestamps to estimate elapsed time.

| Metric | Start | End | Required reporting |
|---|---|---|---|
| Market-data processing | Entry to accepted-tick processing | Market snapshot available to downstream logic | p50, p95, p99, max, sample count |
| Decision processing | Start of primary scorer evaluation | Final blended score and action available | p50, p95, p99, max, sample count |
| Full tick handler | OnTick entry | OnTick return | p50, p95, p99, max, sample count |
| Broker request round trip | Immediately before CTrade Buy/Sell call | Synchronous call returns with result structure | p50, p95, p99, max, retcode distribution |
| Fill confirmation | Request-call return | Exact broker deal/position confirmation | p50, p95, p99, max, timeout/ambiguous count |
| Protection confirmation | Confirmed fill | Broker-retained SL/TP verified | p50, p95, p99, max, failure count |
| Transaction callback delay | Request submission marker | Matching OnTradeTransaction callback observed locally | p50, p95, p99, max; report missing/unmatched callbacks |
| Adverse slippage | Requested executable benchmark | Confirmed deal price | points and normalized spread/ATR distributions |
| Throughput | Broker deal timestamps | Unique confirmed entry deal slices per one-second bucket | mean, p95 bucket, peak, total volume, observation window |

The synchronous request duration is a client-observed round trip. It includes terminal, network, broker and server processing. It is not pure network latency or one-way latency. Transaction callback timing is a separate local observation and must be correlated to the exact order/request before it is reported.

## Outcome classification

Count each unique order request once in the request denominator. Count deal slices separately.

- Accepted: broker response indicates placed, done or done-partial.
- Confirmed fill: one or more unique broker entry deals are reconciled to the exact order.
- Rejected: definitive negative broker response, excluding transport-ambiguous outcomes.
- Requote: explicit requote response, reported separately and also included in definitive rejections.
- Timeout/connection ambiguous: outcome is not assumed rejected; keep it in its own category until broker state reconciliation resolves it.
- Cancelled/expired: terminal order state without a confirmed fill, reported separately.
- Partial fill: confirmed deal volume below requested order volume at the observation boundary. Do not count each partial deal as a separate order request.

Report rejection rate as definitive rejected requests / resolved requests. Report requote rate as requoted requests / resolved requests. Report fill rate as orders with confirmed entry volume / resolved requests. Also report unresolved requests, because excluding them silently can make rates look better than they are.

## Multi-position and load tests

Use a controlled demo environment first. Record terminal build, EA commit, broker, server, account margin mode, VPS region, symbol, symbol contract settings, network route, test interval and market session.

Run each symbol separately before combined-symbol testing:

- XAUUSD
- GBPJPY
- Deriv Volatility 75 (only where the broker exposes the instrument and MT5 trade mode permits it)

For each symbol, test:
1. One managed position.
2. Two simultaneous managed positions.
3. Four simultaneous managed positions.
4. Eight simultaneous managed positions, only if broker/account limits and risk controls permit.
5. Mixed entry/exit activity with partial fills and protective-stop modifications.
6. Variable spread conditions: normal, elevated and abrupt widening.
7. Busy market periods and quiet periods.
8. Recovery after terminal restart with open managed positions.

Never force position counts by bypassing the EA's risk controls. Use controlled, small demo exposure and broker-supported order limits. Do not generate artificial request floods against a broker.

## Required result set

For every test run, preserve raw event CSVs and produce:
- Latency distributions by stage, not just averages.
- Request, acknowledgement, deal and completed-position counts.
- Retcode counts, requotes, definitive rejections, timeouts and unresolved outcomes.
- Slippage distributions, grouped by spread regime and symbol.
- Confirmed deal-slice throughput and completed-order throughput as separate metrics.
- Queue overflow, dropped telemetry events and journal persistence health.
- Results by simultaneous managed-position count.
- CPU, memory, terminal ping and VPS/network observations where available.

A run with telemetry overflow, missing timestamps, unmatched request/callback correlation or unhealthy persistence is not valid for latency certification.

## Comparison and acceptance

Do not impose a universal millisecond target across different brokers, symbols and execution models. Establish a baseline per broker-symbol-session combination, then compare candidate builds against the same conditions.

A performance change is accepted only when:
- No safety, lifecycle, recovery or risk invariant regresses.
- p95 and p99 are reported alongside sample counts and maxima.
- Rejection, requote, timeout and slippage rates do not deteriorate beyond predeclared tolerances.
- Multi-position load does not cause unbounded queue growth, dropped events or material latency collapse.
- The exact same test matrix is run on the baseline and candidate build.
- Native MetaEditor compilation and controlled MT5 testing are recorded separately from source-level CI.

## Current evidence boundary

The EA already has local tick and order-call profiling, execution-quality journaling, broker-retcode observation and broker-confirmed entry-deal throughput telemetry. Existing order-call timing spans more than the synchronous broker request, so it must not be presented as a pure request round trip. Stage-level market-data and decision timings, exact request/callback correlation, and controlled multi-position benchmark results remain to be established.

No HFT performance claim is justified until reproducible measurements exist across the intended broker, VPS, symbols and load conditions.

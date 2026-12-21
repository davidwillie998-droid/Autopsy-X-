# AUTOPSY X OpenAI Advisory Integration

## Purpose

The OpenAI bridge is an independent, asynchronous-by-job market-evidence critic. It receives a bounded completed-bar snapshot, returns a structured assessment, and records the result in the EA journal/log stream. It does not submit, modify, close, size, or authorize trades.

## Components

- `MQL5/Include/AutopsyX/OpenAIIntelligenceBridge.mqh`: authenticated MT5 client.
- `MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5`: opt-in timer-side scheduling.
- `server/server.js`: authenticated job queue and OpenAI Responses API adapter.
- `server/test/openai-advisory.test.js`: bridge integration contracts.
- `tests/test_flipdemon_openai_advisory.py`: source wiring and authority contracts.

## Server configuration

Set these environment variables in the bridge host's secret configuration:

- `OPENAI_API_KEY`: an OpenAI API key for the project.
- `OPENAI_MODEL`: a model ID enabled for that API project.
- `BRIDGE_KEY`: the existing bridge authentication secret.

The OpenAI API key must never be placed in MT5 inputs, EA source, dashboard JavaScript, or a `.set` file. API usage is billed separately from ChatGPT subscriptions.

For durable job recovery, configure `OPENAI_JOB_JOURNAL_PATH` to an absolute path on a persistent disk and set `OPENAI_JOB_JOURNAL_PERSISTENCE_ACK=CONFIRMED` only after verifying that the disk survives redeploys and restarts. Without this configuration, `/ai/submit` remains unavailable. Do not point multiple bridge replicas at the same JSON file.

The bridge exposes authenticated endpoints:

- `POST /ai/submit`: validates and queues a closed-bar snapshot, returns HTTP 202.
- `GET /ai/result/:requestId`: returns queued, processing, completed, or failed state.

The queue is bounded and backed by an optional durable JSON job journal. Advisory submission fails closed with HTTP 503 unless `OPENAI_JOB_JOURNAL_PATH` points to verified persistent storage and `OPENAI_JOB_JOURNAL_PERSISTENCE_ACK=CONFIRMED` is set. The journal uses an atomic temporary-file write, file sync, rename, and directory sync where supported. Queued jobs resume after restart. Jobs that were already `processing` at restart are marked failed and are not automatically retried, avoiding duplicate upstream API calls. Completed results retain their original expiry and the EA must still reject stale results. The journal is a single-process file store, not a distributed queue, and must not be shared by multiple bridge replicas.

## MT5 configuration

1. Add the bridge HTTPS host to MT5's allowed WebRequest URLs.
2. Set `InpEnableOpenAIAdvisory=true`.
3. Set `InpOpenAIBridgeUrl` to the bridge base URL, not the OpenAI API URL.
4. Set `InpOpenAIBridgeKey` to the existing bridge key.
5. Keep the OpenAI API key only in the bridge host's environment.
6. Start in `ANALYSIS_ONLY` and inspect the `AUTOPSY X GPT ADVISORY` journal messages.

The EA submits at most one symbol snapshot at a time, includes twelve chronologically validated completed M15 OHLCV bars, polls on the timer, and never performs network I/O in `OnTick` or `OnTradeTransaction`. Timer-side WebRequest calls have a bounded timeout and occur after broker reconciliation, campaign management, execution decisions, and durable telemetry.

## Assessment contract

The structured result contains source identity, direction, regime, confidence, recommendation, evidence summary, contradictions, risk flags, analysis time, expiry time, and the fixed `ADVISORY_ONLY` authority marker.

Recommendations are limited to:

- `SUPPORT_SIGNAL`
- `CHALLENGE_SIGNAL`
- `NO_OPINION`

They are not broker permissions. Existing local market-data, strategy, portfolio, survival-capacity, lot-sizing, broker-preflight, campaign-intent, and execution-integrity gates remain authoritative.

## Validation still required

- Node bridge tests and CI.
- Native MetaEditor compile with zero errors and warnings.
- MT5 demo validation of WebRequest allowlisting, timeout behaviour, queue restart, polling, and stale-response rejection.
- API project model access, key configuration, latency, and cost checks.
- Historical replay before any proposal to let GPT assessments influence a deterministic evidence gate.

No profitability or model-accuracy claim is made by this integration.

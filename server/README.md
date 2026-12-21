# AUTOPSY X bridge

Local server that keeps your Anthropic API key off the browser. `index.html`'s
"Live Bridge" panel talks to this.

## Setup

```bash
cd server
npm install
cp .env.example .env   # fill in ANTHROPIC_API_KEY and BRIDGE_KEY
npm start
```

Runs on `http://localhost:8787` by default. It binds to `0.0.0.0` so it also
works when deployed (see below) — set `HOST=127.0.0.1` in `.env` if you only
ever want it reachable from your own machine.

In the page's "Live Bridge" panel, set the URL to wherever this is running
and the key to your `BRIDGE_KEY`, then check "Route analysis through this
bridge's /analyze" so the Run Autopsy / Scanner / Research Mode calls go
through here instead of failing against `api.anthropic.com` directly from
the browser.

## Local-only operation (no external AI API)

For a private Windows VPS installation, set `LOCAL_ONLY_MODE=true` in `server/.env`. The server then:

- binds exclusively to `127.0.0.1`, regardless of the `HOST` setting;
- serves the dashboard at `http://127.0.0.1:8787`;
- continues to accept authenticated, read-only MT5 telemetry;
- reports `localOnlyMode: true` from `/health`;
- blocks `/analyze` before any external request, even if an Anthropic key is present.

Set a long random `BRIDGE_KEY` in the local, untracked `.env` file. Open the dashboard on the VPS itself and enter that key in the Live Bridge panel. Do not expose this local service through a public reverse proxy or port-forward. The browser and MT5 terminal must run on the same Windows VPS for this loopback configuration.

### Windows VPS quick start

From PowerShell on the Windows VPS:

```powershell
cd C:\path\to\Autopsy-X-\server
.\setup-local.ps1
.\start-local.ps1
```

The setup script creates an untracked `.env`, generates separate strong `BRIDGE_KEY` and `RISK_COORDINATOR_KEY` values, clears any Anthropic key, and forces local-only mode. Copy `BRIDGE_KEY` into the dashboard's Bridge Key field and the EA's `InpMacroBridgeKey` input. Copy `RISK_COORDINATOR_KEY` into the EA's `InpRiskCoordinatorKey` input. In MT5, allow `http://127.0.0.1:8787` under Tools → Options → Expert Advisors → Allow WebRequest for listed URL. Set both `InpMacroBridgeUrl` and `InpRiskCoordinatorUrl` to `http://127.0.0.1:8787`, enable `InpEnableDashboardTelemetry`, and configure the EA's distributed risk coordinator.

The setup script creates the risk-ledger directory and path but deliberately leaves `RISK_LEDGER_PERSISTENCE_ACK` unset. Verify that the VPS `C:` drive is persistent across restarts before setting `RISK_LEDGER_PERSISTENCE_ACK=CONFIRMED` in `.env`. Until that acknowledgement is made, `/health` reports `riskCoordinatorReady: false` and the EA must keep live entries blocked.

The browser, MT5 terminal and bridge must run on the same VPS because the listener is loopback-only. Node.js 26.15.1 or later is required by the existing server package.

**Local cognition status:** this mode deliberately blocks cloud analysis. The deterministic local cognition engine is a separate implementation boundary and is not yet enabled by this switch. Until that engine is installed and validated, analysis requests return `LOCAL_COGNITION_NOT_READY`; no cloud fallback is attempted. This prevents the dashboard from silently making external API calls.

To restore the existing hosted/API bridge mode, set `LOCAL_ONLY_MODE=false` and configure the hosted deployment as documented below.

---

## Deploy (Render)

`render.yaml` at the repo root is a Render Blueprint for this service.

1. On [Render](https://dashboard.render.com), New → Blueprint → connect this
   GitHub repo. Render reads `render.yaml` and proposes the `autopsy-x-bridge`
   web service.
2. It'll prompt you for `ANTHROPIC_API_KEY` during setup (marked
   `sync: false` in the blueprint so it's never stored in the repo) —
   `BRIDGE_KEY` is auto-generated for you. Both stay in Render's dashboard,
   never in git or in this conversation.
3. Deploy. Render gives you a public URL like
   `https://autopsy-x-bridge.onrender.com`.
4. In the page's Live Bridge panel: that URL, and the `BRIDGE_KEY` value
   from Render's dashboard (Environment tab).
5. Keep `ALLOWED_ORIGIN` set to the exact dashboard origin:
   `https://autopsy-x-dashboard.onrender.com`. The Blueprint configures
   `/health` as the bridge service health check.
6. In MT5, add the bridge HTTPS origin to Tools → Options → Expert Advisors →
   "Allow WebRequest for listed URL". In the AUTOPSY X EA inputs, set
   `InpEnableDashboardTelemetry=true`, `InpMacroBridgeUrl` to the bridge base
   URL, and `InpMacroBridgeKey` to the exact Render `BRIDGE_KEY`. These inputs
   are shared with the macro-evidence bridge client. Restart the EA after
   changing them. The publisher sends read-only snapshots from `OnTimer`.

The dashboard reports "BRIDGE ONLINE" only after authenticated `/state`
succeeds. The public `/health` endpoint separately reports whether the bridge
authentication key is configured and whether an EA portfolio snapshot has
arrived within the last 15 seconds. It reports "MT5 TELEMETRY FRESH" only when
an EA portfolio snapshot arrived within that window. "WAITING FOR MT5 EA" means the service is reachable
but no portfolio snapshot has arrived. "MT5 TELEMETRY STALE" means snapshots
have stopped arriving. Render's free service may sleep; its first request can
take a minute or more to wake.

Free-tier Render services spin down after inactivity and take ~30-60s to
wake on the next request — the first analysis call after idle time will be
slow, not broken.

## Endpoints

- `GET /health` — `{ ok, hasAnthropicKey, bridgeAuthReady, mt5TelemetryReceived, mt5TelemetryFresh, telemetryAgeMs, riskCoordinatorReady, macroEvidenceReady }`. This endpoint is public and exposes readiness booleans only, never secret values. MT5 telemetry is fresh only when the most recent portfolio snapshot arrived within 15 seconds.
- `GET /state` (requires `x-bridge-key`) — `{ symbols, account, portfolio, macroEvidence, staleness_ms }`,
  whatever the last `/ingest/*` calls pushed in. The dashboard sends its
  configured bridge key with each `pollBridgeOnce()` request.
- `POST /analyze` (requires `x-bridge-key`) — `{ system, prompt, useSearch }`
  → proxies to `https://api.anthropic.com/v1/messages` and returns the raw
  response.
- `POST /ingest/tick` (requires `x-bridge-key`) — `{ symbol, bid, ask, dom? }`
- `POST /ingest/account` (requires `x-bridge-key`) — `{ balance, equity, margin?, freeMargin?, currency?, leverage?, type? }`
- `POST /ingest/portfolio` (requires `x-bridge-key`) — schema-v1 atomic snapshot containing MT5 account identity/equity, configured symbol quotes and signal/trend readiness, plus broker-selected open positions keyed by decimal-string ticket and `POSITION_IDENTIFIER`. Rejects stale snapshots, duplicate symbol/position identities, invalid prices and malformed rows. Payload size is bounded at 1 MB, with no arbitrary open-position count ceiling. The server stamps receipt time; the dashboard labels terminal snapshot age and displays broker-confirmed positions.
- `POST /ingest/events` (requires `x-bridge-key`) — accepts up to 128 schema-v1 IQ200 execution observations per batch. Idempotency key is terminal ID + event session ID + event ID. Events are committed through atomic temp-file replacement before acknowledgement; retries of the same IDs are harmless.
- `GET /events?offset=0&limit=100` (requires `x-bridge-key`) — returns persisted event pages with stable offset pagination for dashboard replay. The endpoint is read-only and never grants execution authority.
- `GET /macro/:symbol` (requires `x-bridge-key`) — returns only that symbol's persisted macro observations, including server receipt timestamps. Missing symbols return HTTP 404. The EA must independently validate provenance, freshness and completed-history requirements.
- `POST /ingest/macro` (requires `x-bridge-key`) — accepts timestamped interest differential, commercial COT, quarterly shift and seasonality records. Quarterly and seasonal records require completed-period timestamps and at least eight samples. This endpoint stores observations but does not supply or verify upstream market data.
  margin?, freeMargin?, currency?, leverage?, type? }`

## Durable trade-event journal

The authenticated event API remains disabled unless `TRADE_EVENT_JOURNAL_PATH` points to an absolute path on verified persistent storage and `TRADE_EVENT_JOURNAL_PERSISTENCE_ACK=CONFIRMED`. `GET /health` and the EA publisher must treat an unconfigured journal as unavailable. The server validates schema, timestamps, event type, session identity, symbol, magic and decimal-string order/deal/position identifiers. Terminal-generated timestamps use UTC; broker-sourced timestamps retain broker clock provenance and allow a bounded 24-hour clock-zone offset, while estimated timestamps retain a one-minute future tolerance. Duplicate event IDs are acknowledged without adding another record. The JSON journal is written to a temporary file, flushed with file sync, atomically renamed, and followed by a directory sync where the host filesystem supports it before the API acknowledges a batch. The event writer queue is process-local, so run exactly one bridge instance against a given event-journal path. The journal survives process restarts when the configured disk is persistent, and fails closed at its 50,000-event capacity rather than silently deleting history. This is an event observation store, not a broker ledger and not an order authority. The EA now tails its durable IQ200 CSV journal, whose filename is scoped by symbol, account login, broker server and magic number to prevent cross-account event attribution. Legacy unscoped journal files are not auto-imported, because their account provenance cannot be proven. The EA posts bounded batches to `/ingest/events` and advances a terminal-persistent delivery cursor only after a valid bridge acknowledgement. A crash between server commit and cursor persistence safely replays the same terminal/session/event IDs, which the bridge deduplicates. The dashboard polls authenticated `/events` pages and renders the persisted event history as read-only observations. Configure the persistent path and acknowledgement only after verifying the host disk survives restarts and redeploys. The EA publisher still requires MT5 HTTPS allowlisting, a native MetaEditor compile, and broker-terminal verification.

## MT5 telemetry publisher

The FlipDemon EA includes `DashboardTelemetryPublisher.mqh` and publishes an authenticated, read-only portfolio snapshot from its timer. It reuses the bridge URL/key configured for macro evidence. The publisher sends account equity/margin, per-symbol bid/ask and signal/trend readiness, and broker-selected open positions with exact ticket and `POSITION_IDENTIFIER` strings. A campaign ID, setup ID and entry evidence are included only when the position identifier, ticket, symbol, magic and active durable lifecycle record all match; otherwise the row is explicitly marked `lifecycleKnown: false` and no campaign identity is fabricated. It does not submit or manage orders. For a remote bridge, configure its HTTPS host in MT5's WebRequest allowlist. In local-only mode, allow only `http://127.0.0.1:8787`. Set `InpEnableDashboardTelemetry=true`; the default publish interval is five seconds with a one-second HTTP timeout. Publishing occurs after the timer's campaign reconciliation and entry/exit decisions, not in `OnTick`. The dashboard displays the last received snapshot and its age. The bridge cache remains in-memory and is cleared on service restart, so the EA must republish after reconnect. This telemetry is observational and must never be used as the execution-risk ledger or as proof of a campaign lifecycle record.

If `BRIDGE_KEY` is unset, `/analyze` and `/ingest/*` fail closed with HTTP
503 until a key is configured. An incorrect or missing request key returns
HTTP 401. Set a strong `BRIDGE_KEY` in the host's secret environment settings
before using these endpoints.


## FLIPDEMON distributed risk coordinator

Macro evidence is stored separately from the transient tick/account cache. To enable macro ingestion, configure `MACRO_EVIDENCE_PATH` as an absolute file path on the service's verified persistent disk, then set `MACRO_EVIDENCE_PERSISTENCE_ACK=CONFIRMED`. The service reports `macroEvidenceReady: true` from `GET /health` only after the store opens successfully. Without that configuration, `POST /ingest/macro` returns HTTP 503. Writes use a temporary file followed by an atomic rename; if persistence fails, the in-memory record is not updated. This preserves received observations across restarts, but does not create or verify upstream market data.

The bridge's original `/state` cache is in-memory and is **not** an execution-risk authority. FLIPDEMON's coordinator uses a separate SQLite ledger with atomic `BEGIN IMMEDIATE` transactions. It is disabled unless both `RISK_COORDINATOR_KEY` and an absolute `RISK_LEDGER_PATH` are configured. The coordinator has its own `x-risk-coordinator-key` header. It never falls back to `BRIDGE_KEY`.

### Required deployment configuration

- Run Node.js **26.15.1 or later**. The risk ledger uses Node's stable `node:sqlite` API (`Database`), so older Node releases are not supported.
- Attach a persistent disk to the single bridge service instance. Set `RISK_LEDGER_PATH` to a file on that disk (for example, `/var/data/flipdemon-risk.sqlite`) and `MACRO_EVIDENCE_PATH` to a separate file on the same disk (for example, `/var/data/macro-evidence.json`).
- Set a long, random (at least 32 characters) `RISK_COORDINATOR_KEY` in the host's secret environment settings. Do not put it in Git, dashboard JavaScript, or committed EA inputs.
- After verifying both paths are mounted on durable storage that survives service restarts and redeploys, set `RISK_LEDGER_PERSISTENCE_ACK=CONFIRMED` and `MACRO_EVIDENCE_PERSISTENCE_ACK=CONFIRMED`. Without the corresponding explicit acknowledgement, each store stays disabled even if its path is absolute.
- Keep the service to one instance. SQLite WAL is appropriate for one service process and a persistent local disk, not multiple independent replicas or network filesystems.
- Set readiness only when `GET /health` returns `riskCoordinatorReady: true`. If storage or the key is missing, the risk endpoints return HTTP 503.

The existing Render Blueprint intentionally does not create a paid persistent disk or change the service plan. Configure persistent storage and its cost in Render before enabling this coordinator. Without that setup, the EA must reject new entries.

### Risk API contract

All routes require `x-risk-coordinator-key`. Account identity is the MT5 login plus broker server. The server accepts the adaptive account-currency `survivalBudgetMoney` calculated by the authenticated EA survival policy. It never derives a risk budget from a fixed percentage. The value is the account-wide maximum stressed stop-risk allowance for the current reconciled snapshot, before subtracting broker exposure and active reservations. All EA instances sharing an account must publish the same current policy result. Legacy percentage fields are rejected, and migrated legacy database caps are reset to zero until a fresh monetary snapshot arrives.

- `POST /risk/reconcile`: `{login, server, equity, existingRiskMoney, survivalBudgetMoney, snapshotAtMs, snapshotId}`. Publishes a fresh broker-confirmed snapshot. Snapshots older than the configured freshness window or out of order are rejected.
- `POST /risk/reserve`: `{login, server, instanceId, idempotencyKey, riskMoney}`. Atomically checks broker exposure plus every active reservation, including expired reservations with unresolved outcomes, then reserves the proposed stop-risk.
- `POST /risk/reserve` also accepts `symbol` and `intentId` together. The EA persists both before submission, so each reservation is attributable to its exact campaign. Legacy reservations without metadata remain active and are reported as unattributed.
- `POST /risk/reservations`: `{login, server}`. Returns every active reservation, including expired unresolved claims, with owner instance, idempotency key, symbol, intent ID, risk amount and lifecycle timestamps. It reports `allReservationsAttributed` and `unattributedReservationCount`; missing metadata is never inferred from account-wide exposure changes.
- `POST /risk/release`: `{login, server, reservationId, instanceId, equity, existingRiskMoney, survivalBudgetMoney, snapshotAtMs, snapshotId}`. Releases only the originating instance's active reservation after a fresh broker snapshot newer than reservation creation has been accepted. Settled reservations cannot be released. Expiry does not change an active reservation's status or authorize automatic release.
- `POST /risk/settle`: `{login, server, instanceId, reservationId, equity, existingRiskMoney, survivalBudgetMoney, snapshotAtMs, snapshotId}`. Only the originating terminal instance may settle its reservation. A new broker snapshot is required, and the endpoint consumes the reservation and replaces the broker exposure snapshot in one transaction. It reports an over-cap fill rather than hiding it.

Reservations expire after 60 seconds by default. Expiry is not proof that an order failed. An expired reservation remains active and continues to count against the risk budget. A fresh `/risk/reconcile` snapshot records broker exposure but does not consume or release that reservation. The originating terminal must recover the same reservation identity, then explicitly settle it against a post-order broker snapshot if a fill is confirmed, or release it only after a fresh full snapshot proves the order is absent from open positions and active pending orders. Until that owner-controlled resolution succeeds, new reservations are blocked. Never release merely because an order-send call timed out. The MQL5 WebRequest adapter and EA lifecycle hooks are implemented, including startup recovery, pre-entry reservation, post-fill settlement and account-transaction reconciliation. Deployment secrets, durable-disk confirmation, terminal HTTPS allowlisting, MetaEditor compilation and broker-runtime validation remain required before LIVE execution. This service code alone does not authorize EA execution.

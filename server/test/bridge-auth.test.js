import test from 'node:test';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { createServer } from 'node:net';
import { once } from 'node:events';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const SERVER_PATH = new URL('../server.js', import.meta.url);

async function reservePort() {
  const probe = createServer();
  probe.listen(0, '127.0.0.1');
  await once(probe, 'listening');
  const { port } = probe.address();
  await new Promise((resolve, reject) => probe.close(error => error ? reject(error) : resolve()));
  return port;
}

async function startBridge({ bridgeKey, riskCoordinatorKey = '', riskLedgerPath = '', riskLedgerPersistenceAck = '', macroEvidencePath = '', localOnlyMode = false }) {
  const ownedMacroDirectory = macroEvidencePath ? '' : await mkdtemp(join(tmpdir(), 'flipdemon-macro-'));
  const effectiveMacroEvidencePath = macroEvidencePath || join(ownedMacroDirectory, 'macro-evidence.json');
  const port = await reservePort();
  const child = spawn(process.execPath, [SERVER_PATH.pathname], {
    env: {
      ...process.env,
      PORT: String(port),
      HOST: '127.0.0.1',
      BRIDGE_KEY: bridgeKey,
      LOCAL_ONLY_MODE: localOnlyMode ? 'true' : 'false',
      ANTHROPIC_API_KEY: '',
      RISK_COORDINATOR_KEY: riskCoordinatorKey,
      RISK_LEDGER_PATH: riskLedgerPath,
      RISK_LEDGER_PERSISTENCE_ACK: riskLedgerPersistenceAck,
      MACRO_EVIDENCE_PATH: effectiveMacroEvidencePath,
      MACRO_EVIDENCE_PERSISTENCE_ACK: 'CONFIRMED',
    },
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  let output = '';
  child.stdout.on('data', chunk => { output += chunk.toString(); });
  child.stderr.on('data', chunk => { output += chunk.toString(); });
  const baseUrl = `http://127.0.0.1:${port}`;

  try {
    let ready = false;
    for (let attempt = 0; attempt < 100; attempt += 1) {
      if (child.exitCode !== null) throw new Error(`Bridge exited before becoming ready.\n${output}`);
      try {
        const response = await fetch(`${baseUrl}/health`);
        if (response.ok) { ready = true; break; }
      } catch { /* Server is still starting. */ }
      await new Promise(resolve => setTimeout(resolve, 50));
    }
    if (!ready) throw new Error(`Bridge did not become ready.\n${output}`);
    return {
      baseUrl,
      macroEvidencePath: effectiveMacroEvidencePath,
      async close() {
        await new Promise(resolve => {
          const timeout = setTimeout(() => {
            child.kill('SIGKILL');
            resolve();
          }, 2000);
          child.once('exit', () => {
            clearTimeout(timeout);
            resolve();
          });
          child.kill('SIGTERM');
        });
        if (ownedMacroDirectory) await rm(ownedMacroDirectory, { recursive: true, force: true });
      },
    };
  } catch (error) {
    child.kill('SIGKILL');
    if (ownedMacroDirectory) await rm(ownedMacroDirectory, { recursive: true, force: true });
    throw error;
  }
}

test('protected ingest endpoint fails closed when BRIDGE_KEY is missing', async () => {
  const bridge = await startBridge({ bridgeKey: '' });
  try {
    const response = await fetch(`${bridge.baseUrl}/ingest/tick`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ symbol: 'XAUUSD', bid: 2000, ask: 2001 }),
    });
    assert.equal(response.status, 503);
  } finally {
    await bridge.close();
  }
});

test('protected ingest endpoint rejects an invalid bridge key', async () => {
  const bridge = await startBridge({ bridgeKey: 'test-bridge-secret-32-characters-minimum' });
  try {
    const response = await fetch(`${bridge.baseUrl}/ingest/tick`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-bridge-key': 'wrong-key' },
      body: JSON.stringify({ symbol: 'XAUUSD', bid: 2000, ask: 2001 }),
    });
    assert.equal(response.status, 401);
  } finally {
    await bridge.close();
  }
});

test('protected ingest endpoint accepts the configured bridge key', async () => {
  const key = 'test-bridge-secret-32-characters-minimum';
  const bridge = await startBridge({ bridgeKey: key });
  try {
    const response = await fetch(`${bridge.baseUrl}/ingest/tick`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-bridge-key': key },
      body: JSON.stringify({ symbol: 'XAUUSD', bid: 2000, ask: 2001 }),
    });
    assert.equal(response.status, 200);
    assert.deepEqual(await response.json(), { ok: true });
  } finally {
    await bridge.close();
  }
});

test('/analyze rejects a missing key before attempting an upstream API call', async () => {
  const key = 'test-bridge-secret-32-characters-minimum';
  const bridge = await startBridge({ bridgeKey: key });
  try {
    const response = await fetch(`${bridge.baseUrl}/analyze`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ system: 'test', prompt: 'test' }),
    });
    assert.equal(response.status, 401);
  } finally {
    await bridge.close();
  }
});
test('/analyze accepts the configured key before checking upstream credentials', async () => {
  const key = 'test-bridge-secret-32-characters-minimum';
  const bridge = await startBridge({ bridgeKey: key });
  try {
    const response = await fetch(`${bridge.baseUrl}/analyze`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-bridge-key': key },
      body: JSON.stringify({ system: 'test', prompt: 'test' }),
    });
    // The test process deliberately has no Anthropic key. Reaching this
    // response proves bridge authentication passed before upstream handling.
    assert.equal(response.status, 500);
    assert.match((await response.json()).error, /no ANTHROPIC_API_KEY/i);
  } finally {
    await bridge.close();
  }
});
test('/state rejects requests without the bridge key', async () => {
  const key = 'test-bridge-secret-32-characters-minimum';
  const bridge = await startBridge({ bridgeKey: key });
  try {
    const response = await fetch(`${bridge.baseUrl}/state`);
    assert.equal(response.status, 401);
  } finally {
    await bridge.close();
  }
});

test('/state returns account state only with the configured bridge key', async () => {
  const key = 'test-bridge-secret-32-characters-minimum';
  const bridge = await startBridge({ bridgeKey: key });
  try {
    const response = await fetch(`${bridge.baseUrl}/state`, {
      headers: { 'x-bridge-key': key },
    });
    assert.equal(response.status, 200);
    assert.deepEqual(await response.json(), {
      symbols: {},
      account: null,
      portfolio: null,
      macroEvidence: {},
      staleness_ms: null,
    });
  } finally {
    await bridge.close();
  }
});

test('dashboard state polling CORS preflight permits the bridge-key header', async () => {
  const bridge = await startBridge({ bridgeKey: 'test-bridge-secret-32-characters-minimum' });
  try {
    const response = await fetch(`${bridge.baseUrl}/state`, {
      method: 'OPTIONS',
      headers: {
        origin: 'https://autopsy-x-dashboard.onrender.com',
        'access-control-request-method': 'GET',
        'access-control-request-headers': 'x-bridge-key',
      },
    });
    assert.equal(response.status, 204);
    assert.equal(response.headers.get('access-control-allow-origin'), 'https://autopsy-x-dashboard.onrender.com');
    assert.match(response.headers.get('access-control-allow-headers') || '', /x-bridge-key/i);
    assert.match(response.headers.get('access-control-allow-methods') || '', /GET/i);
  } finally {
    await bridge.close();
  }
});
test('/state fails closed when BRIDGE_KEY is not configured', async () => {
  const bridge = await startBridge({ bridgeKey: '' });
  try {
    const response = await fetch(`${bridge.baseUrl}/state`);
    assert.equal(response.status, 503);
  } finally {
    await bridge.close();
  }
});

test('macro evidence ingest requires bridge authentication', async () => {
  const bridge = await startBridge({ bridgeKey: 'test-bridge-secret-32-characters-minimum' });
  try {
    const response = await fetch(`${bridge.baseUrl}/ingest/macro`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ symbol: 'XAUUSD', observations: [] }),
    });
    assert.equal(response.status, 401);
  } finally {
    await bridge.close();
  }
});

test('macro evidence ingest accepts timestamped records and exposes server receipt time', async () => {
  const key = 'test-bridge-secret-32-characters-minimum';
  const bridge = await startBridge({ bridgeKey: key });
  try {
    const now = Date.now();
    const response = await fetch(`${bridge.baseUrl}/ingest/macro`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-bridge-key': key },
      body: JSON.stringify({
        symbol: 'XAUUSD',
        observations: [
          { type: 'interest_differential', source: 'verified-rate-feed', direction: 1,
            confidence: 82, observationAtMs: now - 2000, publicationAtMs: now - 1000 },
          { type: 'commercial_cot', source: 'CFTC-COT', direction: 1,
            confidence: 75, observationAtMs: now - 3000, publicationAtMs: now - 1000 },
          { type: 'quarterly_shift', source: 'quarterly-positioning-study', direction: -1,
            confidence: 65, observationAtMs: now - 4000, publicationAtMs: now - 1000,
            periodEndAtMs: now - 86400000, sampleCount: 12 },
          { type: 'seasonality', source: 'completed-seasonal-history', direction: 1,
            confidence: 70, observationAtMs: now - 5000, publicationAtMs: now - 1000,
            periodEndAtMs: now - 86400000, sampleCount: 10 },
        ],
      }),
    });
    assert.equal(response.status, 200);
    const body = await response.json();
    assert.equal(body.accepted, 4);

    const stateResponse = await fetch(`${bridge.baseUrl}/state`, {
      headers: { 'x-bridge-key': key },
    });
    const state = await stateResponse.json();
    const evidence = state.macroEvidence.XAUUSD;
    assert.equal(evidence.observations.commercial_cot.source, 'CFTC-COT');
    assert.ok(evidence.observations.commercial_cot.receivedAtMs >= now);
    assert.equal(evidence.observations.quarterly_shift.sampleCount, 12);
  } finally {
    await bridge.close();
  }
});


test('/macro/:symbol returns a flat authenticated snapshot for the MT5 adapter', async () => {
  const key = 'test-bridge-secret-32-characters-minimum';
  const bridge = await startBridge({ bridgeKey: key });
  try {
    const now = Date.now();
    const ingest = await fetch(`${bridge.baseUrl}/ingest/macro`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-bridge-key': key },
      body: JSON.stringify({
        symbol: 'XAUUSD',
        observations: [
          { type: 'interest_differential', source: 'verified-rates', direction: 1,
            confidence: 82, observationAtMs: now - 2000, publicationAtMs: now - 1000 },
          { type: 'quarterly_shift', source: 'completed-quarter-study', direction: -1,
            confidence: 68, observationAtMs: now - 3000, publicationAtMs: now - 1000,
            periodEndAtMs: now - 86400000, sampleCount: 12 },
        ],
      }),
    });
    assert.equal(ingest.status, 200);
    const denied = await fetch(`${bridge.baseUrl}/macro/XAUUSD`);
    assert.equal(denied.status, 401);
    const response = await fetch(`${bridge.baseUrl}/macro/XAUUSD`, {
      headers: { 'x-bridge-key': key },
    });
    assert.equal(response.status, 200);
    const body = await response.json();
    assert.equal(body.symbol, 'XAUUSD');
    assert.equal(body.observations.interest_differential.direction, 1);
    assert.equal(body.observations.interest_differential.source, 'verified-rates');
    assert.equal(body.observations.quarterly_shift.sampleCount, 12);
    assert.equal(body.observations.commercial_cot, undefined);
  } finally {
    await bridge.close();
  }
});

test('/macro/:symbol rejects malformed symbols', async () => {
  const bridge = await startBridge({ bridgeKey: 'test-bridge-secret-32-characters-minimum' });
  try {
    const response = await fetch(`${bridge.baseUrl}/macro/!`, {
      headers: { 'x-bridge-key': 'test-bridge-secret-32-characters-minimum' },
    });
    assert.equal(response.status, 400);
  } finally {
    await bridge.close();
  }
});

test('macro evidence survives bridge process restart on the configured persistent path', async () => {
  const directory = await mkdtemp(join(tmpdir(), 'flipdemon-macro-restart-'));
  const macroEvidencePath = join(directory, 'macro-evidence.json');
  const key = 'test-bridge-secret-32-characters-minimum';
  const now = Date.now();
  const payload = {
    symbol: 'GBPJPY',
    observations: [{
      type: 'commercial_cot', source: 'CFTC-COT', direction: -1, confidence: 77,
      observationAtMs: now - 2000, publicationAtMs: now - 1000,
    }],
  };
  let first;
  let second;
  try {
    first = await startBridge({ bridgeKey: key, macroEvidencePath });
    const ingest = await fetch(`${first.baseUrl}/ingest/macro`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-bridge-key': key },
      body: JSON.stringify(payload),
    });
    assert.equal(ingest.status, 200);
    await first.close();
    first = null;

    second = await startBridge({ bridgeKey: key, macroEvidencePath });
    const stateResponse = await fetch(`${second.baseUrl}/state`, {
      headers: { 'x-bridge-key': key },
    });
    assert.equal(stateResponse.status, 200);
    const state = await stateResponse.json();
    assert.equal(state.macroEvidence.GBPJPY.observations.commercial_cot.direction, -1);
    assert.equal(state.macroEvidence.GBPJPY.observations.commercial_cot.source, 'CFTC-COT');
  } finally {
    if (first) await first.close();
    if (second) await second.close();
    await rm(directory, { recursive: true, force: true });
  }
});

test('per-symbol macro read endpoint requires bridge authentication', async () => {
  const bridge = await startBridge({ bridgeKey: 'test-bridge-secret-32-characters-minimum' });
  try {
    const response = await fetch(`${bridge.baseUrl}/macro/XAUUSD`);
    assert.equal(response.status, 401);
  } finally {
    await bridge.close();
  }
});

test('per-symbol macro read endpoint returns only the requested symbol evidence', async () => {
  const key = 'test-bridge-secret-32-characters-minimum';
  const bridge = await startBridge({ bridgeKey: key });
  try {
    const now = Date.now();
    const ingest = await fetch(`${bridge.baseUrl}/ingest/macro`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-bridge-key': key },
      body: JSON.stringify({
        symbol: 'XAUUSD',
        observations: [{
          type: 'interest_differential', source: 'verified-yield-source',
          direction: 1, confidence: 80,
          observationAtMs: now - 2000, publicationAtMs: now - 1000,
        }],
      }),
    });
    assert.equal(ingest.status, 200);

    const response = await fetch(`${bridge.baseUrl}/macro/xauusd`, {
      headers: { 'x-bridge-key': key },
    });
    assert.equal(response.status, 200);
    const body = await response.json();
    assert.equal(body.symbol, 'XAUUSD');
    assert.equal(body.observations.interest_differential.source, 'verified-yield-source');
    assert.ok(body.observations.interest_differential.receivedAtMs >= now);
    assert.equal((await fetch(`${bridge.baseUrl}/macro/GBPJPY`, {
      headers: { 'x-bridge-key': key },
    })).status, 404);
  } finally {
    await bridge.close();
  }
});

test('macro evidence rejects future, stale, and incomplete quarterly observations', async () => {
  const key = 'test-bridge-secret-32-characters-minimum';
  const bridge = await startBridge({ bridgeKey: key });
  try {
    const now = Date.now();
    const headers = { 'content-type': 'application/json', 'x-bridge-key': key };
    const invalid = [
      { type: 'interest_differential', source: 'feed', direction: 1, confidence: 80,
        observationAtMs: now + 2000, publicationAtMs: now + 3000 },
      { type: 'commercial_cot', source: 'feed', direction: 1, confidence: 80,
        observationAtMs: now - 20 * 86400000, publicationAtMs: now - 20 * 86400000 },
      { type: 'quarterly_shift', source: 'feed', direction: 1, confidence: 80,
        observationAtMs: now - 2000, publicationAtMs: now - 1000,
        periodEndAtMs: now + 1000, sampleCount: 7 },
    ];
    for (const observation of invalid) {
      const response = await fetch(`${bridge.baseUrl}/ingest/macro`, {
        method: 'POST', headers,
        body: JSON.stringify({ symbol: 'XAUUSD', observations: [observation] }),
      });
      assert.equal(response.status, 400);
    }
  } finally {
    await bridge.close();
  }
});

test('/state exposes ingested account and tick data only to an authenticated caller', async () => {
  const key = 'test-bridge-secret-32-characters-minimum';
  const bridge = await startBridge({ bridgeKey: key });
  try {
    const headers = { 'content-type': 'application/json', 'x-bridge-key': key };
    const tick = await fetch(`${bridge.baseUrl}/ingest/tick`, {
      method: 'POST',
      headers,
      body: JSON.stringify({ symbol: 'XAUUSD', bid: 2345.1, ask: 2345.4 }),
    });
    assert.equal(tick.status, 200);

    const account = await fetch(`${bridge.baseUrl}/ingest/account`, {
      method: 'POST',
      headers,
      body: JSON.stringify({ balance: 1000, equity: 995, currency: 'USD' }),
    });
    assert.equal(account.status, 200);

    const denied = await fetch(`${bridge.baseUrl}/state`);
    assert.equal(denied.status, 401);

    const allowed = await fetch(`${bridge.baseUrl}/state`, {
      headers: { 'x-bridge-key': key },
    });
    assert.equal(allowed.status, 200);
    const state = await allowed.json();
    assert.equal(state.symbols.XAUUSD.bid, 2345.1);
    assert.equal(state.symbols.XAUUSD.ask, 2345.4);
    assert.equal(state.account.balance, 1000);
    assert.equal(state.account.equity, 995);
    assert.equal(state.account.currency, 'USD');

    // Authenticated MT5 portfolio ingress preserves full-width broker identifiers and verified campaign state.
    const portfolioNow = Date.now();
    const payload = {
      schemaVersion: 1,
      terminalId: 'MT5-test-terminal',
      publishedAtMs: portfolioNow,
      account: {
        login: '12345678', server: 'Broker-Demo',
        balance: 1000, equity: 1025, margin: 25, freeMargin: 1000,
        currency: 'USD', leverage: 500, type: '0',
      },
      symbols: [{
        symbol: 'XAUUSDm', bid: 2300.1, ask: 2300.3, spreadPoints: 20,
        initialized: true, directionReady: true, signalReady: true,
        signalDirection: 1, trendDirection: 1,
      }],
      positions: [{
        ticket: '18446744073709551614',
        positionIdentifier: '18446744073709551613',
        magic: '24091500',
        symbol: 'XAUUSDm', direction: 1, volume: 0.1,
        openPrice: 2299.5, currentPrice: 2300.1,
        profit: 6.0, swap: -0.1, stopLoss: 2290, takeProfit: 2320,
        openedAtMs: portfolioNow - 60000,
        lifecycleKnown: true, campaignId: 'campaign-001', setupId: 'setup-001',
        entryModel: 'FLIPDEMON', entryReason: 'M15_RETEST', entryConfidence: 82,
        entryBuyScore: 91, entrySellScore: 12, initialStop: 2290, initialTarget: 2320,
      }],
    };

    const portfolioDenied = await fetch(bridge.baseUrl + '/ingest/portfolio', {
      method: 'POST', headers: { 'content-type': 'application/json' },
      body: JSON.stringify(payload),
    });
    assert.equal(portfolioDenied.status, 401);

    const portfolioAccepted = await fetch(bridge.baseUrl + '/ingest/portfolio', {
      method: 'POST', headers,
      body: JSON.stringify(payload),
    });
    assert.equal(portfolioAccepted.status, 200);
    const portfolioStateResponse = await fetch(bridge.baseUrl + '/state', {
      headers: { 'x-bridge-key': key },
    });
    const portfolioState = await portfolioStateResponse.json();
    assert.equal(portfolioState.portfolio.positions[0].ticket, payload.positions[0].ticket);
    assert.equal(portfolioState.portfolio.positions[0].positionIdentifier, payload.positions[0].positionIdentifier);
    assert.equal(portfolioState.portfolio.positions[0].campaignId, 'campaign-001');
    assert.equal(portfolioState.portfolio.positions[0].lifecycleKnown, true);
    assert.equal(portfolioState.portfolio.symbols[0].symbol, 'XAUUSDm');
    assert.equal(portfolioState.symbols.XAUUSDM.symbol, 'XAUUSDm');

    const stale = { ...payload, publishedAtMs: portfolioNow - 30000 };
    const staleResponse = await fetch(bridge.baseUrl + '/ingest/portfolio', {
      method: 'POST', headers,
      body: JSON.stringify(stale),
    });
    assert.equal(staleResponse.status, 400);

    const duplicate = {
      ...payload, publishedAtMs: Date.now(),
      positions: [payload.positions[0], { ...payload.positions[0], ticket: '99' }],
    };
    const duplicateResponse = await fetch(bridge.baseUrl + '/ingest/portfolio', {
      method: 'POST', headers,
      body: JSON.stringify(duplicate),
    });
    assert.equal(duplicateResponse.status, 400);
  } finally {
    await bridge.close();
  }
});


test('/health reports the risk coordinator disabled when durable-ledger configuration is incomplete', async () => {
  const bridge = await startBridge({ bridgeKey: 'test-bridge-secret-32-characters-minimum' });
  try {
    const response = await fetch(`${bridge.baseUrl}/health`);
    assert.equal(response.status, 200);
    const health = await response.json();
    assert.equal(health.ok, true);
    assert.equal(health.riskCoordinatorReady, false);
  } finally {
    await bridge.close();
  }
});

test('/health reports the risk coordinator ready only after ledger initialization and explicit persistence acknowledgement', async () => {
  const directory = await mkdtemp(join(tmpdir(), 'flipdemon-risk-health-'));
  const key = 'test-risk-coordinator-secret-32-characters';
  const bridge = await startBridge({
    bridgeKey: 'test-bridge-secret-32-characters-minimum',
    riskCoordinatorKey: key,
    riskLedgerPath: join(directory, 'risk.sqlite'),
    riskLedgerPersistenceAck: 'CONFIRMED',
  });
  try {
    const response = await fetch(`${bridge.baseUrl}/health`);
    assert.equal(response.status, 200);
    const health = await response.json();
    assert.equal(health.ok, true);
    assert.equal(health.riskCoordinatorReady, true);
  } finally {
    await bridge.close();
    await rm(directory, { recursive: true, force: true });
  }
});




test('/health reports bridge authentication readiness without exposing credentials', async () => {
  const bridge = await startBridge({ bridgeKey: 'test-bridge-secret-32-characters-minimum' });
  try {
    const response = await fetch(`${bridge.baseUrl}/health`);
    assert.equal(response.status, 200);
    const health = await response.json();
    assert.equal(health.ok, true);
    assert.equal(health.bridgeAuthReady, true);
    assert.equal(health.mt5TelemetryReceived, false);
    assert.equal(health.mt5TelemetryFresh, false);
    assert.equal(health.telemetryAgeMs, null);
    assert.equal(JSON.stringify(health).includes('test-bridge-secret'), false);
  } finally {
    await bridge.close();
  }
});

test('local-only mode serves the dashboard, reports its mode, and blocks cloud analysis', async () => {
  const key = 'test-bridge-secret-32-characters-minimum';
  const bridge = await startBridge({ bridgeKey: key, localOnlyMode: true });
  try {
    const healthResponse = await fetch(`${bridge.baseUrl}/health`);
    assert.equal(healthResponse.status, 200);
    const health = await healthResponse.json();
    assert.equal(health.localOnlyMode, true);
    assert.equal(health.hasAnthropicKey, false);

    const dashboardResponse = await fetch(bridge.baseUrl + '/');
    assert.equal(dashboardResponse.status, 200);
    assert.match(dashboardResponse.headers.get('content-type') || '', /text\/html/i);
    const dashboardHtml = await dashboardResponse.text();
    assert.match(dashboardHtml, /AUTOPSY X/i);
    assert.equal(dashboardHtml.includes('<script src="https://unpkg.com/metaapi.cloud-sdk"></script>'), false);
    assert.equal(dashboardHtml.includes('fonts.googleapis.com'), false);
    assert.match(dashboardHtml, /Local-only mode blocks cloud research calls/i);
    assert.match(dashboardHtml, /No cloud fallback is permitted/i);

    const analysisResponse = await fetch(bridge.baseUrl + '/analyze', {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-bridge-key': key },
      body: JSON.stringify({ system: 'test', prompt: 'test' }),
    });
    assert.equal(analysisResponse.status, 503);
    const body = await analysisResponse.json();
    assert.equal(body.code, 'LOCAL_COGNITION_NOT_READY');
    assert.match(body.error, /cloud fallback is prohibited/i);
  } finally {
    await bridge.close();
  }
});


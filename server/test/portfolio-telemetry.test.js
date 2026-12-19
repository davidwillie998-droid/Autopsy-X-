import test from 'node:test';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { createServer } from 'node:net';
import { once } from 'node:events';

const SERVER_PATH = new URL('../server.js', import.meta.url);

async function reservePort() {
  const probe = createServer();
  probe.listen(0, '127.0.0.1');
  await once(probe, 'listening');
  const { port } = probe.address();
  await new Promise((resolveClose, reject) => probe.close(error => error ? reject(error) : resolveClose()));
  return port;
}

async function startBridge(key) {
  const port = await reservePort();
  const child = spawn(process.execPath, [SERVER_PATH.pathname], {
    env: {
      ...process.env,
      PORT: String(port),
      HOST: '127.0.0.1',
      BRIDGE_KEY: key,
      ANTHROPIC_API_KEY: '',
      RISK_COORDINATOR_KEY: '',
      RISK_LEDGER_PATH: '',
      RISK_LEDGER_PERSISTENCE_ACK: '',
      MACRO_EVIDENCE_PATH: '',
      MACRO_EVIDENCE_PERSISTENCE_ACK: '',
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
        const response = await fetch(baseUrl + '/health');
        if (response.ok) { ready = true; break; }
      } catch {}
      await new Promise(resolveWait => setTimeout(resolveWait, 50));
    }
    if (!ready) throw new Error(`Bridge did not become ready.\n${output}`);
    return {
      baseUrl,
      async close() {
        await new Promise(resolveExit => {
          const timeout = setTimeout(() => {
            child.kill('SIGKILL');
            resolveExit();
          }, 2000);
          child.once('exit', () => {
            clearTimeout(timeout);
            resolveExit();
          });
          child.kill('SIGTERM');
        });
      },
    };
  } catch (error) {
    child.kill('SIGKILL');
    throw error;
  }
}

test('authenticated MT5 portfolio ingress preserves exact broker identifiers and rejects incomplete snapshots', async () => {
  const key = 'test-bridge-key-for-portfolio-ingress-123456';
  const bridge = await startBridge(key);
  const baseUrl = bridge.baseUrl;
  try {
    const now = Date.now();
    const payload = {
      schemaVersion: 1,
      terminalId: 'MT5-test-terminal',
      publishedAtMs: now,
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
        openedAtMs: now - 60000,
        lifecycleKnown: true, campaignId: 'campaign-001', setupId: 'setup-001',
        entryModel: 'FLIPDEMON', entryReason: 'M15_RETEST', entryConfidence: 82,
        entryBuyScore: 91, entrySellScore: 12, initialStop: 2290, initialTarget: 2320,
      }],
    };

    const unauthenticated = await fetch(baseUrl + '/ingest/portfolio', {
      method: 'POST', headers: { 'content-type': 'application/json' },
      body: JSON.stringify(payload),
    });
    assert.equal(unauthenticated.status, 401);

    const accepted = await fetch(baseUrl + '/ingest/portfolio', {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-bridge-key': key },
      body: JSON.stringify(payload),
    });
    assert.equal(accepted.status, 200);
    const acceptedBody = await accepted.json();
    assert.equal(acceptedBody.positions, 1);

    const stateResponse = await fetch(baseUrl + '/state', {
      headers: { 'x-bridge-key': key },
    });
    assert.equal(stateResponse.status, 200);
    const state = await stateResponse.json();
    assert.equal(state.portfolio.positions[0].ticket, payload.positions[0].ticket);
    assert.equal(state.portfolio.positions[0].positionIdentifier, payload.positions[0].positionIdentifier);
    assert.equal(state.portfolio.positions[0].campaignId, 'campaign-001');
    assert.equal(state.portfolio.positions[0].lifecycleKnown, true);
    assert.equal(state.portfolio.symbols[0].symbol, 'XAUUSDm');
    assert.equal(state.symbols.XAUUSDM.symbol, 'XAUUSDm');

    const stale = { ...payload, publishedAtMs: now - 30000 };
    const staleResponse = await fetch(baseUrl + '/ingest/portfolio', {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-bridge-key': key },
      body: JSON.stringify(stale),
    });
    assert.equal(staleResponse.status, 400);

    const duplicate = {
      ...payload,
      publishedAtMs: Date.now(),
      positions: [payload.positions[0], { ...payload.positions[0], ticket: '99' }],
    };
    const duplicateResponse = await fetch(baseUrl + '/ingest/portfolio', {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-bridge-key': key },
      body: JSON.stringify(duplicate),
    });
    assert.equal(duplicateResponse.status, 400);
  } finally {
    await bridge.close();
  }
});

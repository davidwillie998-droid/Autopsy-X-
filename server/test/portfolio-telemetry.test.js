import test from 'node:test';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { createServer } from 'node:net';
import { setTimeout as delay } from 'node:timers/promises';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const SERVER_DIR = resolve(dirname(fileURLToPath(import.meta.url)), '..');

async function freePort() {
  const server = createServer();
  await new Promise((resolveListen, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', resolveListen);
  });
  const port = server.address().port;
  await new Promise(resolveClose => server.close(resolveClose));
  return port;
}

async function waitForHealth(url, child) {
  for (let attempt = 0; attempt < 100; attempt++) {
    if (child.exitCode !== null) throw new Error('Bridge process exited before health check.');
    try {
      const response = await fetch(url + '/health');
      if (response.ok) return;
    } catch {}
    await delay(50);
  }
  throw new Error('Bridge health endpoint did not become ready.');
}

test('authenticated MT5 portfolio ingress preserves exact broker identifiers and rejects incomplete snapshots', async () => {
  const port = await freePort();
  const key = 'test-bridge-key-for-portfolio-ingress-123456';
  const baseUrl = `http://127.0.0.1:${port}`;
  const child = spawn(process.execPath, ['server.js'], {
    cwd: SERVER_DIR,
    env: {
      ...process.env,
      PORT: String(port),
      HOST: '127.0.0.1',
      BRIDGE_KEY: key,
      ALLOWED_ORIGIN: '*',
      ANTHROPIC_API_KEY: '',
      RISK_COORDINATOR_KEY: '',
      RISK_LEDGER_PATH: '',
      RISK_LEDGER_PERSISTENCE_ACK: '',
      MACRO_EVIDENCE_PATH: '',
      MACRO_EVIDENCE_PERSISTENCE_ACK: '',
    },
    stdio: 'ignore',
  });
  try {
    await waitForHealth(baseUrl, child);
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
    child.kill('SIGTERM');
    await Promise.race([
      new Promise(resolveExit => child.once('exit', resolveExit)),
      delay(2000),
    ]);
    if (child.exitCode === null) child.kill('SIGKILL');
  }
});

import test from 'node:test';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { createServer } from 'node:net';
import { once } from 'node:events';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const SERVER_PATH = new URL('../server.js', import.meta.url);
const KEY = 'trade-event-test-bridge-key-32-characters';

async function reservePort() {
  const probe = createServer();
  probe.listen(0, '127.0.0.1');
  await once(probe, 'listening');
  const { port } = probe.address();
  await new Promise((resolve, reject) => probe.close(error => error ? reject(error) : resolve()));
  return port;
}

async function startBridge(journalPath) {
  const port = await reservePort();
  const child = spawn(process.execPath, [SERVER_PATH.pathname], {
    env: {
      ...process.env, PORT: String(port), HOST: '127.0.0.1',
      BRIDGE_KEY: KEY, ANTHROPIC_API_KEY: '',
      TRADE_EVENT_JOURNAL_PATH: journalPath,
      TRADE_EVENT_JOURNAL_PERSISTENCE_ACK: 'CONFIRMED',
    },
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  let output = '';
  child.stdout.on('data', chunk => { output += chunk.toString(); });
  child.stderr.on('data', chunk => { output += chunk.toString(); });
  const baseUrl = `http://127.0.0.1:${port}`;
  let ready = false;
  for (let attempt = 0; attempt < 100; attempt += 1) {
    if (child.exitCode !== null) throw new Error(`Bridge exited early.\n${output}`);
    try {
      const response = await fetch(`${baseUrl}/health`);
      if (response.ok) { ready = true; break; }
    } catch { /* server starting */ }
    await new Promise(resolve => setTimeout(resolve, 50));
  }
  if (!ready) throw new Error(`Bridge did not start.\n${output}`);
  return {
    baseUrl,
    async close() {
      await new Promise(resolve => {
        const timeout = setTimeout(() => { child.kill('SIGKILL'); resolve(); }, 2000);
        child.once('exit', () => { clearTimeout(timeout); resolve(); });
        child.kill('SIGTERM');
      });
    },
  };
}

function event(eventId, overrides = {}) {
  return {
    schemaVersion: 1, eventId, eventType: 'DEAL_FILLED',
    eventTimeMsc: Date.now(), timeSource: 1,
    sessionId: 'mt5-session-001', decisionId: 'decision-001',
    intentId: 'intent-001', campaignId: 'campaign-001',
    orderTicket: '18446744073709551614',
    dealTicket: String(9000000000000000000n + BigInt(eventId)),
    positionIdentifier: '18446744073709551613',
    symbol: 'XAUUSDm', magic: '24091500', direction: 1, orderType: 0,
    requestedVolume: 0.4, confirmedVolume: 0.4,
    requestedPrice: 2300.1, fillPrice: 2300.2,
    bid: 2300.1, ask: 2300.3, pointSize: 0.01, tickSize: 0.01,
    retcode: 10009, retcodeExternal: 0, reasonCode: 0,
    ...overrides,
  };
}

test('trade-event ingress authenticates, validates, deduplicates and persists replay-safe events', async () => {
  const directory = await mkdtemp(join(tmpdir(), 'flipdemon-trade-events-'));
  const journalPath = join(directory, 'trade-events.json');
  let bridge;
  let restarted;
  try {
    bridge = await startBridge(journalPath);
    const payload = { terminalId: 'MT5-terminal-001', events: [event(1), event(2, { eventType: 'BROKER_ACK', dealTicket: '0', confirmedVolume: 0 })] };

    const denied = await fetch(`${bridge.baseUrl}/ingest/events`, {
      method: 'POST', headers: { 'content-type': 'application/json' },
      body: JSON.stringify(payload),
    });
    assert.equal(denied.status, 401);

    const accepted = await fetch(`${bridge.baseUrl}/ingest/events`, {
      method: 'POST', headers: { 'content-type': 'application/json', 'x-bridge-key': KEY },
      body: JSON.stringify(payload),
    });
    assert.equal(accepted.status, 200);
    assert.deepEqual(await accepted.json().then(({ accepted, duplicates, total }) => ({ accepted, duplicates, total })),
      { accepted: 2, duplicates: 0, total: 2 });

    const replay = await fetch(`${bridge.baseUrl}/ingest/events`, {
      method: 'POST', headers: { 'content-type': 'application/json', 'x-bridge-key': KEY },
      body: JSON.stringify(payload),
    });
    assert.deepEqual(await replay.json().then(({ accepted, duplicates, total }) => ({ accepted, duplicates, total })),
      { accepted: 0, duplicates: 2, total: 2 });

    const malformed = await fetch(`${bridge.baseUrl}/ingest/events`, {
      method: 'POST', headers: { 'content-type': 'application/json', 'x-bridge-key': KEY },
      body: JSON.stringify({ terminalId: 'MT5-terminal-001', events: [event(3, { positionIdentifier: 'not-a-ticket' })] }),
    });
    assert.equal(malformed.status, 400);

    const readDenied = await fetch(`${bridge.baseUrl}/events`);
    assert.equal(readDenied.status, 401);
    const page = await fetch(`${bridge.baseUrl}/events?offset=0&limit=1`, {
      headers: { 'x-bridge-key': KEY },
    });
    assert.equal(page.status, 200);
    const firstPage = await page.json();
    assert.equal(firstPage.events.length, 1);
    assert.equal(firstPage.events[0].orderTicket, '18446744073709551614');
    assert.equal(firstPage.nextOffset, 1);

    await bridge.close();
    bridge = null;
    restarted = await startBridge(journalPath);
    const afterRestart = await fetch(`${restarted.baseUrl}/events?offset=1&limit=10`, {
      headers: { 'x-bridge-key': KEY },
    });
    const secondPage = await afterRestart.json();
    assert.equal(afterRestart.status, 200);
    assert.equal(secondPage.total, 2);
    assert.equal(secondPage.events[0].eventId, 2);
    assert.equal(secondPage.events[0].eventType, 'BROKER_ACK');
  } finally {
    if (bridge) await bridge.close();
    if (restarted) await restarted.close();
    await rm(directory, { recursive: true, force: true });
  }
});

test('trade-event journal stays disabled without explicit persistent-storage acknowledgement', async () => {
  const port = await reservePort();
  const child = spawn(process.execPath, [SERVER_PATH.pathname], {
    env: { ...process.env, PORT: String(port), HOST: '127.0.0.1', BRIDGE_KEY: KEY,
      TRADE_EVENT_JOURNAL_PATH: '/tmp/unused-trade-events.json',
      TRADE_EVENT_JOURNAL_PERSISTENCE_ACK: '' },
    stdio: ['ignore', 'ignore', 'ignore'],
  });
  const baseUrl = `http://127.0.0.1:${port}`;
  try {
    let ready = false;
    for (let attempt = 0; attempt < 100; attempt += 1) {
      try { if ((await fetch(`${baseUrl}/health`)).ok) { ready = true; break; } } catch { /* starting */ }
      await new Promise(resolve => setTimeout(resolve, 50));
    }
    assert.equal(ready, true);
    const response = await fetch(`${baseUrl}/ingest/events`, {
      method: 'POST', headers: { 'content-type': 'application/json', 'x-bridge-key': KEY },
      body: JSON.stringify({ terminalId: 'MT5-terminal-001', events: [event(1)] }),
    });
    assert.equal(response.status, 503);
  } finally {
    await new Promise(resolve => {
      const timeout = setTimeout(() => { child.kill('SIGKILL'); resolve(); }, 2000);
      child.once('exit', () => { clearTimeout(timeout); resolve(); });
      child.kill('SIGTERM');
    });
  }
});


test('concurrent event batches serialize without losing acknowledged records', async () => {
  const directory = await mkdtemp(join(tmpdir(), 'flipdemon-trade-events-concurrent-'));
  const journalPath = join(directory, 'trade-events.json');
  let bridge;
  try {
    bridge = await startBridge(journalPath);
    const send = eventId => fetch(`${bridge.baseUrl}/ingest/events`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-bridge-key': KEY },
      body: JSON.stringify({ terminalId: 'MT5-terminal-concurrent', events: [event(eventId)] }),
    });
    const responses = await Promise.all([send(11), send(12)]);
    const bodies = await Promise.all(responses.map(response => response.json()));
    assert.deepEqual(responses.map(response => response.status), [200, 200]);
    assert.equal(bodies.reduce((sum, body) => sum + body.accepted, 0), 2);
    const read = await fetch(`${bridge.baseUrl}/events?offset=0&limit=10`, {
      headers: { 'x-bridge-key': KEY },
    });
    const page = await read.json();
    assert.equal(read.status, 200);
    assert.equal(page.total, 2);
    assert.deepEqual(page.events.map(item => item.eventId).sort((a, b) => a - b), [11, 12]);
  } finally {
    if (bridge) await bridge.close();
    await rm(directory, { recursive: true, force: true });
  }
});


test('trade-event validation tolerates broker clock offsets but rejects implausible estimated future times', async () => {
  const directory = await mkdtemp(join(tmpdir(), 'flipdemon-trade-events-clock-'));
  const journalPath = join(directory, 'trade-events.json');
  let bridge;
  try {
    bridge = await startBridge(journalPath);
    const send = async (record) => fetch(bridge.baseUrl + '/ingest/events', {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-bridge-key': KEY },
      body: JSON.stringify({ terminalId: 'MT5-terminal-clock', events: [record] }),
    });
    const brokerClock = await send(event(31, {
      timeSource: 1,
      eventTimeMsc: Date.now() + 2 * 60 * 60 * 1000,
    }));
    assert.equal(brokerClock.status, 200);
    const estimatedClock = await send(event(32, {
      timeSource: 2,
      eventTimeMsc: Date.now() + 2 * 60 * 60 * 1000,
    }));
    assert.equal(estimatedClock.status, 400);
  } finally {
    if (bridge) await bridge.close();
    await rm(directory, { recursive: true, force: true });
  }
});

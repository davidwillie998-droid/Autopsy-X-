import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { test } from 'node:test';

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

async function startBridge(port, bridgeKey) {
  const child = spawn(process.execPath, ['server.js'], {
    cwd: process.cwd(),
    env: {
      ...process.env,
      PORT: String(port),
      HOST: '127.0.0.1',
      BRIDGE_KEY: bridgeKey,
      ANTHROPIC_API_KEY: '',
      RISK_COORDINATOR_KEY: '',
      RISK_LEDGER_PATH: '',
      RISK_LEDGER_PERSISTENCE_ACK: '',
    },
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  let output = '';
  child.stdout.on('data', (chunk) => { output += chunk.toString(); });
  child.stderr.on('data', (chunk) => { output += chunk.toString(); });

  const origin = `http://127.0.0.1:${port}`;
  for (let attempt = 0; attempt < 80; attempt += 1) {
    if (child.exitCode !== null) {
      throw new Error(`Bridge exited during startup: ${output}`);
    }
    try {
      const response = await fetch(`${origin}/health`);
      if (response.ok) return { child, origin, output: () => output };
    } catch {}
    await sleep(50);
  }
  child.kill();
  throw new Error(`Bridge did not become healthy: ${output}`);
}

async function stopBridge(child) {
  if (child.exitCode !== null) return;
  child.kill('SIGTERM');
  await Promise.race([once(child, 'exit'), sleep(2000)]);
  if (child.exitCode === null) child.kill('SIGKILL');
}

test('state, analysis and ingestion require the configured bridge key', async () => {
  const port = 19000 + (process.pid % 10000);
  const bridge = await startBridge(port, 'staging-test-secret');
  try {
    const noKey = await fetch(`${bridge.origin}/state`);
    assert.equal(noKey.status, 401);

    const wrongKey = await fetch(`${bridge.origin}/state`, {
      headers: { 'x-bridge-key': 'wrong-secret' },
    });
    assert.equal(wrongKey.status, 401);

    const state = await fetch(`${bridge.origin}/state`, {
      headers: { 'x-bridge-key': 'staging-test-secret' },
    });
    assert.equal(state.status, 200);

    const analysisWithoutKey = await fetch(`${bridge.origin}/analyze`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ system: 'test', prompt: 'test' }),
    });
    assert.equal(analysisWithoutKey.status, 401);

    const ingestWithoutKey = await fetch(`${bridge.origin}/ingest/tick`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ symbol: 'XAUUSD', bid: 2000, ask: 2001 }),
    });
    assert.equal(ingestWithoutKey.status, 401);

    const ingestWithKey = await fetch(`${bridge.origin}/ingest/tick`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'x-bridge-key': 'staging-test-secret',
      },
      body: JSON.stringify({ symbol: 'XAUUSD', bid: 2000, ask: 2001 }),
    });
    assert.equal(ingestWithKey.status, 200);
  } finally {
    await stopBridge(bridge.child);
  }
});

test('missing bridge key configuration fails closed with HTTP 503', async () => {
  const port = 29000 + (process.pid % 10000);
  const bridge = await startBridge(port, '');
  try {
    const state = await fetch(`${bridge.origin}/state`);
    assert.equal(state.status, 503);

    const analyze = await fetch(`${bridge.origin}/analyze`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ system: 'test', prompt: 'test' }),
    });
    assert.equal(analyze.status, 503);

    const ingest = await fetch(`${bridge.origin}/ingest/tick`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ symbol: 'XAUUSD', bid: 2000, ask: 2001 }),
    });
    assert.equal(ingest.status, 503);
  } finally {
    await stopBridge(bridge.child);
  }
});

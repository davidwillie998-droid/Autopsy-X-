import test from 'node:test';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { createServer } from 'node:net';
import { once } from 'node:events';
import { mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const SERVER_PATH = new URL('../server.js', import.meta.url);
const BRIDGE_KEY = 'test-bridge-secret-32-characters-minimum';

async function reservePort() {
  const probe = createServer();
  probe.listen(0, '127.0.0.1');
  await once(probe, 'listening');
  const { port } = probe.address();
  await new Promise((resolve, reject) =>
    probe.close(error => error ? reject(error) : resolve()));
  return port;
}

async function startBridgeWithStoredEvidence(stored) {
  const directory = await mkdtemp(join(tmpdir(), 'flipdemon-macro-invalid-'));
  const macroEvidencePath = join(directory, 'macro-evidence.json');
  await writeFile(macroEvidencePath, JSON.stringify(stored), 'utf8');
  const port = await reservePort();
  const child = spawn(process.execPath, [SERVER_PATH.pathname], {
    env: {
      ...process.env,
      PORT: String(port),
      HOST: '127.0.0.1',
      BRIDGE_KEY,
      ANTHROPIC_API_KEY: '',
      MACRO_EVIDENCE_PATH: macroEvidencePath,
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
      if (child.exitCode !== null) {
        throw new Error(`Bridge exited before becoming ready.\n${output}`);
      }
      try {
        const response = await fetch(`${baseUrl}/health`);
        if (response.ok) { ready = true; break; }
      } catch { /* Server is still starting. */ }
      await new Promise(resolve => setTimeout(resolve, 50));
    }
    if (!ready) throw new Error(`Bridge did not become ready.\n${output}`);
    return {
      baseUrl,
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
        await rm(directory, { recursive: true, force: true });
      },
    };
  } catch (error) {
    child.kill('SIGKILL');
    await rm(directory, { recursive: true, force: true });
    throw error;
  }
}

function validStoredEvidence(now = Date.now()) {
  const receivedAtMs = now - 500;
  return {
    XAUUSD: {
      symbol: 'XAUUSD',
      receivedAtMs,
      observations: {
        commercial_cot: {
          type: 'commercial_cot',
          source: 'CFTC-COT',
          direction: 1,
          confidence: 75,
          observationAtMs: now - 3000,
          publicationAtMs: now - 2000,
          receivedAtMs,
        },
      },
    },
  };
}

async function assertInvalidStoreFailsClosed(stored) {
  const bridge = await startBridgeWithStoredEvidence(stored);
  try {
    const healthResponse = await fetch(`${bridge.baseUrl}/health`);
    assert.equal(healthResponse.status, 200);
    const health = await healthResponse.json();
    assert.equal(health.macroEvidenceReady, false);

    const readResponse = await fetch(`${bridge.baseUrl}/macro/XAUUSD`, {
      headers: { 'x-bridge-key': BRIDGE_KEY },
    });
    assert.equal(readResponse.status, 404);

    const ingestResponse = await fetch(`${bridge.baseUrl}/ingest/macro`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'x-bridge-key': BRIDGE_KEY,
      },
      body: JSON.stringify({
        symbol: 'XAUUSD',
        observations: [{
          type: 'commercial_cot',
          source: 'CFTC-COT',
          direction: 1,
          confidence: 75,
          observationAtMs: Date.now() - 2000,
          publicationAtMs: Date.now() - 1000,
        }],
      }),
    });
    assert.equal(ingestResponse.status, 503);
  } finally {
    await bridge.close();
  }
}

test('startup rejects persisted observations whose category key disagrees with their type', async () => {
  const stored = validStoredEvidence();
  stored.XAUUSD.observations.interest_differential =
    stored.XAUUSD.observations.commercial_cot;
  delete stored.XAUUSD.observations.commercial_cot;
  await assertInvalidStoreFailsClosed(stored);
});

test('startup rejects persisted observations with receipt time before publication', async () => {
  const stored = validStoredEvidence();
  stored.XAUUSD.observations.commercial_cot.receivedAtMs =
    stored.XAUUSD.observations.commercial_cot.publicationAtMs - 1;
  await assertInvalidStoreFailsClosed(stored);
});

test('startup rejects persisted symbol records that have exceeded the evidence freshness window', async () => {
  const now = Date.now();
  const stored = validStoredEvidence(now - 15 * 24 * 60 * 60 * 1000);
  await assertInvalidStoreFailsClosed(stored);
});

test('startup rejects a non-object persisted macro evidence root', async () => {
  await assertInvalidStoreFailsClosed([]);
});

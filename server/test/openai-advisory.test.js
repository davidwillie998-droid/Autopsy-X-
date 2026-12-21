import test from 'node:test';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { createServer } from 'node:net';
import { once } from 'node:events';
import { mkdtemp, rm, writeFile } from 'node:fs/promises';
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

async function startBridge({ bridgeKey, openAiKey = '', openAiModel = '', journalJobs = null }) {
  const directory = await mkdtemp(join(tmpdir(), 'autopsy-openai-'));
  const port = await reservePort();
  const journalPath = join(directory, 'openai-jobs.json');
  if (journalJobs) await writeFile(journalPath, JSON.stringify({ schemaVersion: 1, jobs: journalJobs }));
  const child = spawn(process.execPath, [SERVER_PATH.pathname], {
    env: {
      ...process.env,
      PORT: String(port),
      HOST: '127.0.0.1',
      BRIDGE_KEY: bridgeKey,
      OPENAI_API_KEY: openAiKey,
      OPENAI_MODEL: openAiModel,
      OPENAI_JOB_JOURNAL_PATH: journalJobs ? journalPath : '',
      OPENAI_JOB_JOURNAL_PERSISTENCE_ACK: journalJobs ? 'CONFIRMED' : '',
      ANTHROPIC_API_KEY: '',
      MACRO_EVIDENCE_PATH: join(directory, 'macro-evidence.json'),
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
      async close() {
        await new Promise(resolve => {
          const timeout = setTimeout(() => { child.kill('SIGKILL'); resolve(); }, 2000);
          child.once('exit', () => { clearTimeout(timeout); resolve(); });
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

const KEY = 'test-bridge-secret-with-at-least-32-characters';

test('durable advisory journal restores completed results and fails interrupted jobs safely', async () => {
  const now = Date.now();
  const publishedAtMs = now - 1000;
  const recentBars = Array.from({ length: 8 }, (_, index) => {
    const timeMs = publishedAtMs - (7 - index) * 15 * 60 * 1000;
    return { timeMs, open: 2000, high: 2002, low: 1998, close: 2001, tickVolume: 100 };
  });
  const snapshot = {
    symbol: 'XAUUSD', timeframe: 'PERIOD_M15',
    barTimeMs: recentBars[recentBars.length - 1].timeMs,
    bid: 2000, ask: 2001, spreadPoints: 10,
    signalReady: true, trendReady: true,
    signalDirection: 1, trendDirection: 1,
    buyScore: 80, sellScore: 20, confidence: 60,
    regimeCode: 0, recentBars,
  };
  const completedId = 'restored-completed-request-1234';
  const interruptedId = 'restored-processing-request-1234';
  const expiredId = 'restored-expired-request-12345';
  const common = {
    snapshot, publishedAtMs, createdAtMs: now - 900,
    updatedAtMs: now - 800, completedAtMs: now - 700,
    error: null,
  };
  const journalJobs = [
    {
      ...common, requestId: completedId, status: 'completed',
      assessment: {
        schemaVersion: 1, requestId: completedId, symbol: snapshot.symbol,
        timeframe: snapshot.timeframe, barTimeMs: snapshot.barTimeMs,
        direction: 'BUY', regime: 'TRENDING', confidence: 60,
        recommendation: 'SUPPORT_SIGNAL', evidenceSummary: 'Restored fixture.',
        contradictions: [], riskFlags: [], analysisAtMs: now - 800,
        expiryAtMs: now + 60000, authority: 'ADVISORY_ONLY',
      },
    },
    {
      ...common, requestId: interruptedId, status: 'processing',
      assessment: null, completedAtMs: null,
    },
    {
      ...common, requestId: expiredId, status: 'completed',
      assessment: {
        schemaVersion: 1, requestId: expiredId, symbol: snapshot.symbol,
        timeframe: snapshot.timeframe, barTimeMs: snapshot.barTimeMs,
        direction: 'BUY', regime: 'TRENDING', confidence: 60,
        recommendation: 'SUPPORT_SIGNAL', evidenceSummary: 'Expired fixture.',
        contradictions: [], riskFlags: [], analysisAtMs: now - 120000,
        expiryAtMs: now - 1, authority: 'ADVISORY_ONLY',
      },
    },
  ];
  const bridge = await startBridge({
    bridgeKey: KEY, openAiKey: 'test-only-key', openAiModel: 'test-model', journalJobs,
  });
  try {
    const health = await (await fetch(`${bridge.baseUrl}/health`)).json();
    assert.equal(health.openAiReady, true);
    const completed = await fetch(`${bridge.baseUrl}/ai/result/${completedId}`, {
      headers: { 'x-bridge-key': KEY },
    });
    const completedBody = await completed.json();
    assert.equal(completedBody.status, 'completed');
    assert.equal(completedBody.assessment.authority, 'ADVISORY_ONLY');
    const expired = await fetch(`${bridge.baseUrl}/ai/result/${expiredId}`, {
      headers: { 'x-bridge-key': KEY },
    });
    assert.equal(expired.status, 404);

    const interrupted = await fetch(`${bridge.baseUrl}/ai/result/${interruptedId}`, {
      headers: { 'x-bridge-key': KEY },
    });
    const interruptedBody = await interrupted.json();
    assert.equal(interruptedBody.status, 'failed');
    assert.match(interruptedBody.error, /Bridge restarted while this request was processing/);
  } finally {
    await bridge.close();
  }
});

test('OpenAI advisory readiness is false when API credentials are absent', async () => {
  const bridge = await startBridge({ bridgeKey: KEY });
  try {
    const response = await fetch(`${bridge.baseUrl}/health`);
    const body = await response.json();
    assert.equal(response.status, 200);
    assert.equal(body.openAiReady, false);
  } finally {
    await bridge.close();
  }
});

test('OpenAI advisory submission requires bridge authentication', async () => {
  const bridge = await startBridge({ bridgeKey: KEY });
  try {
    const response = await fetch(`${bridge.baseUrl}/ai/submit`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({}),
    });
    assert.equal(response.status, 401);
  } finally {
    await bridge.close();
  }
});

test('OpenAI advisory fails closed when server-side credentials are absent', async () => {
  const bridge = await startBridge({ bridgeKey: KEY });
  try {
    const response = await fetch(`${bridge.baseUrl}/ai/submit`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-bridge-key': KEY },
      body: JSON.stringify({}),
    });
    assert.equal(response.status, 503);
    assert.match((await response.json()).error, /OPENAI_API_KEY and OPENAI_MODEL/);
  } finally {
    await bridge.close();
  }
});

test('OpenAI advisory rejects valid requests when durable job storage is not configured', async () => {
  const bridge = await startBridge({ bridgeKey: KEY, openAiKey: 'test-only-key', openAiModel: 'test-model' });
  try {
    const publishedAtMs = Date.now();
    const bars = Array.from({ length: 8 }, (_, index) => {
      const timeMs = publishedAtMs - (7 - index) * 15 * 60 * 1000;
      return { timeMs, open: 2000, high: 2002, low: 1998, close: 2001, tickVolume: 100 };
    });
    const response = await fetch(`${bridge.baseUrl}/ai/submit`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-bridge-key': KEY },
      body: JSON.stringify({
        schemaVersion: 1,
        requestId: 'durable-journal-required-12345',
        publishedAtMs,
        snapshot: {
          symbol: 'XAUUSD', timeframe: 'PERIOD_M15',
          barTimeMs: bars[bars.length - 1].timeMs,
          bid: 2000, ask: 2001, spreadPoints: 10,
          signalReady: true, trendReady: true,
          signalDirection: 1, trendDirection: 1,
          buyScore: 80, sellScore: 20, confidence: 60,
          regimeCode: 0, recentBars: bars,
        },
      }),
    });
    assert.equal(response.status, 503);
    assert.match((await response.json()).error, /durable job journal/);
  } finally {
    await bridge.close();
  }
});

test('OpenAI advisory validates the closed-bar envelope before upstream access', async () => {
  const bridge = await startBridge({ bridgeKey: KEY, openAiKey: 'test-only-key', openAiModel: 'test-model' });
  try {
    const response = await fetch(`${bridge.baseUrl}/ai/submit`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-bridge-key': KEY },
      body: JSON.stringify({
        schemaVersion: 1,
        requestId: 'request-id-with-valid-length-1234',
        publishedAtMs: Date.now(),
        snapshot: {
          symbol: 'XAUUSD',
          timeframe: 'PERIOD_M15',
          barTimeMs: Date.now() + 60000,
          bid: 2000,
          ask: 2001,
          spreadPoints: 10,
          signalReady: true,
          trendReady: true,
          signalDirection: 1,
          trendDirection: 1,
          buyScore: 80,
          sellScore: 20,
          confidence: 60,
          regimeCode: 0,
        },
      }),
    });
    assert.equal(response.status, 400);
    assert.match((await response.json()).error, /snapshot/);
  } finally {
    await bridge.close();
  }
});

test('OpenAI result polling requires bridge authentication and validates request IDs', async () => {
  const bridge = await startBridge({ bridgeKey: KEY });
  try {
    const unauthorized = await fetch(`${bridge.baseUrl}/ai/result/request-id-with-valid-length-1234`);
    assert.equal(unauthorized.status, 401);
    const invalid = await fetch(`${bridge.baseUrl}/ai/result/short`, {
      headers: { 'x-bridge-key': KEY },
    });
    assert.equal(invalid.status, 400);
  } finally {
    await bridge.close();
  }
});

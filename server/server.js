import 'dotenv/config';
import express from 'express';
import cors from 'cors';
import { timingSafeEqual } from 'node:crypto';
import { isAbsolute, dirname } from 'node:path';
import { mkdir, open, readFile, rename, writeFile } from 'node:fs/promises';
import { openRiskLedger, RiskLedgerError } from './risk-ledger.js';

const ANTHROPIC_API_KEY = process.env.ANTHROPIC_API_KEY || '';
const OPENAI_API_KEY = process.env.OPENAI_API_KEY || '';
const OPENAI_MODEL = process.env.OPENAI_MODEL || '';
const OPENAI_JOB_JOURNAL_PATH = process.env.OPENAI_JOB_JOURNAL_PATH || '';
const OPENAI_JOB_JOURNAL_PERSISTENCE_ACK = process.env.OPENAI_JOB_JOURNAL_PERSISTENCE_ACK || '';
const BRIDGE_KEY = process.env.BRIDGE_KEY || '';
const PORT = process.env.PORT || 8787;
const MODEL = process.env.ANTHROPIC_MODEL || 'claude-sonnet-5';
// Bind to all interfaces by default so this reaches the outside world on a
// host like Render/Railway (they route to the container's PORT, not just
// localhost). Set HOST=127.0.0.1 to restrict to local-machine-only use.
const HOST = process.env.HOST || '0.0.0.0';
const ALLOWED_ORIGIN = process.env.ALLOWED_ORIGIN || 'https://autopsy-x-dashboard.onrender.com';
const RISK_COORDINATOR_KEY = process.env.RISK_COORDINATOR_KEY || '';
const RISK_LEDGER_PATH = process.env.RISK_LEDGER_PATH || '';
const RISK_LEDGER_PERSISTENCE_ACK = process.env.RISK_LEDGER_PERSISTENCE_ACK || '';
const RISK_RESERVATION_TTL_MS = Number(process.env.RISK_RESERVATION_TTL_MS || 60000);
const RISK_MAX_SNAPSHOT_AGE_MS = Number(process.env.RISK_MAX_SNAPSHOT_AGE_MS || 15000);
const MACRO_EVIDENCE_PATH = process.env.MACRO_EVIDENCE_PATH || '';
const MACRO_EVIDENCE_PERSISTENCE_ACK = process.env.MACRO_EVIDENCE_PERSISTENCE_ACK || '';
const TRADE_EVENT_JOURNAL_PATH = process.env.TRADE_EVENT_JOURNAL_PATH || '';
const TRADE_EVENT_JOURNAL_PERSISTENCE_ACK = process.env.TRADE_EVENT_JOURNAL_PERSISTENCE_ACK || '';

if (!ANTHROPIC_API_KEY) {
  console.warn('WARNING: ANTHROPIC_API_KEY is not set. /analyze will return an error until it is.');
}
if (!BRIDGE_KEY) {
  console.warn('WARNING: BRIDGE_KEY is not set — /analyze and /ingest/* will reject requests with HTTP 503 until authentication is configured.');
}

let riskLedger = null;
if (RISK_COORDINATOR_KEY.length >= 32 && isAbsolute(RISK_LEDGER_PATH) &&
    RISK_LEDGER_PERSISTENCE_ACK === 'CONFIRMED') {
  try {
    riskLedger = openRiskLedger(RISK_LEDGER_PATH, {
      reservationTtlMs: RISK_RESERVATION_TTL_MS,
      maxSnapshotAgeMs: RISK_MAX_SNAPSHOT_AGE_MS,
    });
    console.log('FLIPDEMON distributed risk ledger initialized.');
  } catch (error) {
    console.error('FLIPDEMON risk ledger initialization failed:', error.message);
  }
} else {
  console.warn('FLIPDEMON distributed risk coordinator disabled: require a 32+ character RISK_COORDINATOR_KEY, absolute RISK_LEDGER_PATH, and RISK_LEDGER_PERSISTENCE_ACK=CONFIRMED after verifying the path is on persistent storage.');
}

const app = express();
app.use(cors({ origin: ALLOWED_ORIGIN }));
app.use(express.json({ limit: '1mb' }));

const analyzeHits = new Map();
const openAiJobs = new Map();
const OPENAI_JOB_TTL_MS = 10 * 60 * 1000;
const OPENAI_JOB_MAX = 128;
const OPENAI_ACTIVE_MAX = 4;
const OPENAI_REQUEST_TIMEOUT_MS = 12000;
let openAiActiveJobs = 0;
let openAiJobJournalReady = false;
let openAiJobWriteQueue = Promise.resolve();


function validateStoredOpenAiJobs(stored, now = Date.now()) {
  if (!stored || typeof stored !== 'object' || stored.schemaVersion !== 1 ||
      !Array.isArray(stored.jobs) || stored.jobs.length > OPENAI_JOB_MAX) {
    throw new Error('Stored OpenAI advisory journal schema is invalid.');
  }
  const seen = new Set();
  const restored = [];
  for (const job of stored.jobs) {
    if (!job || typeof job !== 'object' || typeof job.requestId !== 'string' ||
        !/^[A-Za-z0-9._:-]{16,128}$/.test(job.requestId) || seen.has(job.requestId) ||
        !Number.isSafeInteger(job.publishedAtMs) || job.publishedAtMs <= 0 ||
        job.publishedAtMs > now + 60000 ||
        !Number.isSafeInteger(job.createdAtMs) || job.createdAtMs <= 0 ||
        job.createdAtMs > now + 60000 ||
        !['queued', 'processing', 'completed', 'failed'].includes(job.status)) {
      throw new Error('Stored OpenAI advisory journal contains an invalid job envelope.');
    }
    seen.add(job.requestId);
    if (now - job.publishedAtMs > OPENAI_JOB_TTL_MS ||
        now - job.createdAtMs > OPENAI_JOB_TTL_MS) continue;
    if (validateOpenAiSnapshot({ schemaVersion: 1, requestId: job.requestId,
      publishedAtMs: job.publishedAtMs, snapshot: job.snapshot }, job.publishedAtMs)) {
      throw new Error('Stored OpenAI advisory journal contains an invalid market snapshot.');
    }
    if (job.status === 'completed' && job.assessment &&
        Number.isSafeInteger(job.assessment.expiryAtMs) &&
        job.assessment.expiryAtMs <= now) continue;
    if (job.status === 'completed' && (!job.assessment ||
        job.assessment.requestId !== job.requestId ||
        job.assessment.authority !== 'ADVISORY_ONLY' ||
        !Number.isSafeInteger(job.assessment.expiryAtMs) ||
        job.assessment.symbol !== job.snapshot.symbol ||
        job.assessment.timeframe !== job.snapshot.timeframe ||
        job.assessment.barTimeMs !== job.snapshot.barTimeMs)) {
      throw new Error('Stored OpenAI advisory journal contains an invalid assessment.');
    }
    const recovered = { ...job };
    if (recovered.status === 'processing') {
      recovered.status = 'failed';
      recovered.error = 'Bridge restarted while this request was processing. Submit a fresh advisory request; automatic retry is disabled to avoid duplicate upstream calls.';
      recovered.completedAtMs = now;
      recovered.updatedAtMs = now;
      recovered.assessment = null;
    } else if (recovered.status === 'queued' && now - recovered.publishedAtMs > 120000) {
      recovered.status = 'failed';
      recovered.error = 'Queued snapshot expired before restart recovery. Submit a fresh advisory request.';
      recovered.completedAtMs = now;
      recovered.updatedAtMs = now;
    }
    restored.push(recovered);
  }
  return restored;
}

async function persistOpenAiJobJournal() {
  if (!openAiJobJournalReady) return;
  const snapshot = {
    schemaVersion: 1,
    jobs: [...openAiJobs.values()].map(job => ({ ...job })),
  };
  openAiJobWriteQueue = openAiJobWriteQueue.catch(() => {}).then(async () => {
    const temporaryPath = OPENAI_JOB_JOURNAL_PATH + '.' + process.pid + '.tmp';
    const file = await open(temporaryPath, 'w', 0o600);
    try {
      await file.writeFile(JSON.stringify(snapshot), { encoding: 'utf8' });
      await file.sync();
    } finally {
      await file.close();
    }
    await rename(temporaryPath, OPENAI_JOB_JOURNAL_PATH);
    let directory;
    try {
      directory = await open(dirname(OPENAI_JOB_JOURNAL_PATH), 'r');
      await directory.sync();
    } catch (error) {
      if (!['EINVAL', 'ENOTSUP', 'EISDIR', 'EPERM'].includes(error.code)) throw error;
    } finally {
      if (directory) await directory.close();
    }
  });
  return openAiJobWriteQueue;
}

async function initializeOpenAiJobJournal() {
  if (!isAbsolute(OPENAI_JOB_JOURNAL_PATH) ||
      OPENAI_JOB_JOURNAL_PERSISTENCE_ACK !== 'CONFIRMED') {
    console.warn('OpenAI advisory job persistence disabled: configure an absolute path on durable storage and OPENAI_JOB_JOURNAL_PERSISTENCE_ACK=CONFIRMED after verifying the mount.');
    return;
  }
  try {
    await mkdir(dirname(OPENAI_JOB_JOURNAL_PATH), { recursive: true });
    let restored = [];
    try {
      restored = validateStoredOpenAiJobs(
        JSON.parse(await readFile(OPENAI_JOB_JOURNAL_PATH, 'utf8')));
    } catch (error) {
      if (error.code !== 'ENOENT') throw error;
    }
    for (const job of restored) openAiJobs.set(job.requestId, job);
    openAiJobJournalReady = true;
    await persistOpenAiJobJournal();
    console.log('Persistent OpenAI advisory job journal initialized.');
  } catch (error) {
    openAiJobJournalReady = false;
    openAiJobs.clear();
    console.error('OpenAI advisory job journal initialization failed; advisory submission will remain unavailable:', error.message);
  }
}

function validateOpenAiSnapshot(body, now = Date.now()) {
  if (!body || typeof body !== 'object' || Array.isArray(body) ||
      body.schemaVersion !== 1 ||
      typeof body.requestId !== 'string' ||
      !/^[A-Za-z0-9._:-]{16,128}$/.test(body.requestId) ||
      !Number.isSafeInteger(body.publishedAtMs) ||
      body.publishedAtMs <= 0 || body.publishedAtMs > now + 60000 ||
      now - body.publishedAtMs > 120000 ||
      !body.snapshot || typeof body.snapshot !== 'object' || Array.isArray(body.snapshot)) {
    return 'Invalid or stale OpenAI advisory request envelope.';
  }
  const s = body.snapshot;
  const finite = value => typeof value === 'number' && Number.isFinite(value);
  if (typeof s.symbol !== 'string' || !/^[A-Za-z0-9][A-Za-z0-9 ._#@+-]{1,63}$/.test(s.symbol) ||
      typeof s.timeframe !== 'string' || !/^PERIOD_[A-Z0-9]+$/.test(s.timeframe) ||
      !Number.isSafeInteger(s.barTimeMs) || s.barTimeMs <= 0 ||
      s.barTimeMs > body.publishedAtMs ||
      !finite(s.bid) || s.bid <= 0 ||
      !finite(s.ask) || s.ask < s.bid ||
      !finite(s.spreadPoints) || s.spreadPoints < 0 ||
      typeof s.signalReady !== 'boolean' || typeof s.trendReady !== 'boolean' ||
      ![-1, 0, 1].includes(s.signalDirection) ||
      ![-1, 0, 1].includes(s.trendDirection) ||
      !finite(s.buyScore) || s.buyScore < 0 || s.buyScore > 100 ||
      !finite(s.sellScore) || s.sellScore < 0 || s.sellScore > 100 ||
      !finite(s.confidence) || s.confidence < 0 || s.confidence > 100 ||
      !Number.isInteger(s.regimeCode) || s.regimeCode < 0 || s.regimeCode > 8 ||
      !Array.isArray(s.recentBars) || s.recentBars.length < 8 || s.recentBars.length > 32) {
    return 'Invalid OpenAI advisory market snapshot.';
  }
  let previousBarTimeMs = 0;
  for (const bar of s.recentBars) {
    if (!bar || typeof bar !== 'object' || Array.isArray(bar) ||
        !Number.isSafeInteger(bar.timeMs) || bar.timeMs <= previousBarTimeMs ||
        bar.timeMs > s.barTimeMs ||
        !finite(bar.open) || bar.open <= 0 ||
        !finite(bar.high) || bar.high <= 0 ||
        !finite(bar.low) || bar.low <= 0 ||
        !finite(bar.close) || bar.close <= 0 ||
        bar.high < Math.max(bar.open, bar.close) ||
        bar.low > Math.min(bar.open, bar.close) ||
        bar.high < bar.low ||
        !Number.isSafeInteger(bar.tickVolume) || bar.tickVolume < 0) {
      return 'Invalid or non-chronological OpenAI closed-bar history.';
    }
    previousBarTimeMs = bar.timeMs;
  }
  if (previousBarTimeMs !== s.barTimeMs) {
    return 'OpenAI closed-bar history does not end on the declared signal bar.';
  }
  return null;
}

function extractOpenAiOutputText(response) {
  if (typeof response?.output_text === 'string' && response.output_text.length) {
    return response.output_text;
  }
  const parts = [];
  for (const item of response?.output || []) {
    if (item?.type === 'message') {
      for (const content of item.content || []) {
        if (content?.type === 'refusal') throw new Error('OpenAI declined the advisory request.');
        if (content?.type === 'output_text' && typeof content.text === 'string') parts.push(content.text);
      }
    }
  }
  if (!parts.length) throw new Error('OpenAI returned no structured advisory output.');
  return parts.join('');
}

function validateOpenAiAssessment(value, job, now = Date.now()) {
  const s = job.snapshot;
  if (!value || typeof value !== 'object' || Array.isArray(value) ||
      value.schemaVersion !== 1 ||
      value.requestId !== job.requestId ||
      value.symbol !== s.symbol ||
      value.timeframe !== s.timeframe ||
      value.barTimeMs !== s.barTimeMs ||
      !['BUY', 'SELL', 'NEUTRAL'].includes(value.direction) ||
      !['TRENDING', 'RANGING', 'HIGH_VOLATILITY', 'TRANSITION', 'UNKNOWN'].includes(value.regime) ||
      typeof value.confidence !== 'number' || !Number.isFinite(value.confidence) ||
      value.confidence < 0 || value.confidence > 100 ||
      !['SUPPORT_SIGNAL', 'CHALLENGE_SIGNAL', 'NO_OPINION'].includes(value.recommendation) ||
      typeof value.evidenceSummary !== 'string' || value.evidenceSummary.length > 1200 ||
      !Array.isArray(value.contradictions) || value.contradictions.length > 8 ||
      !value.contradictions.every(x => typeof x === 'string' && x.length <= 240) ||
      !Array.isArray(value.riskFlags) || value.riskFlags.length > 8 ||
      !value.riskFlags.every(x => typeof x === 'string' && x.length <= 240)) {
    throw new Error('OpenAI advisory output failed schema and source-identity validation.');
  }
  return {
    ...value,
    analysisAtMs: now,
    expiryAtMs: now + 60000,
    authority: 'ADVISORY_ONLY',
  };
}

async function runOpenAiAdvisory(job) {
  job.status = 'processing';
  job.updatedAtMs = Date.now();
  try {
    await persistOpenAiJobJournal();
    const schema = {
      type: 'object',
      additionalProperties: false,
      properties: {
        schemaVersion: { type: 'integer', enum: [1] },
        requestId: { type: 'string' },
        symbol: { type: 'string' },
        timeframe: { type: 'string' },
        barTimeMs: { type: 'integer' },
        direction: { type: 'string', enum: ['BUY', 'SELL', 'NEUTRAL'] },
        regime: { type: 'string', enum: ['TRENDING', 'RANGING', 'HIGH_VOLATILITY', 'TRANSITION', 'UNKNOWN'] },
        confidence: { type: 'number', minimum: 0, maximum: 100 },
        recommendation: { type: 'string', enum: ['SUPPORT_SIGNAL', 'CHALLENGE_SIGNAL', 'NO_OPINION'] },
        evidenceSummary: { type: 'string', maxLength: 1200 },
        contradictions: { type: 'array', maxItems: 8, items: { type: 'string', maxLength: 240 } },
        riskFlags: { type: 'array', maxItems: 8, items: { type: 'string', maxLength: 240 } },
      },
      required: ['schemaVersion', 'requestId', 'symbol', 'timeframe', 'barTimeMs', 'direction',
        'regime', 'confidence', 'recommendation', 'evidenceSummary', 'contradictions', 'riskFlags'],
    };
    const instructions = [
      'You are the AUTOPSY X independent market-evidence critic.',
      'Analyze only the supplied MT5 snapshot. Do not invent indicators, prices, news, account state, or missing data.',
      'Treat heuristic confidence as a score, not a calibrated probability of profit.',
      'Compare signal direction with trend direction and the supplied scores. Identify conflicts and missing evidence.',
      'Return a conservative, concise assessment. Use UNKNOWN or NO_OPINION when evidence is incomplete.',
      'Use the supplied recentBars as chronological closed M15 OHLCV evidence. Do not infer data beyond the final closed bar. You have no trading, order, position, sizing, stop, exit, or account-control authority.',
      'Your output is advisory telemetry only. Never issue instructions to execute a trade.',
      'Copy requestId, symbol, timeframe and barTimeMs exactly from the input.',
    ].join(' ');
    const upstream = await fetch('https://api.openai.com/v1/responses', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${OPENAI_API_KEY}`,
      },
      signal: AbortSignal.timeout(OPENAI_REQUEST_TIMEOUT_MS),
      body: JSON.stringify({
        model: OPENAI_MODEL,
        max_output_tokens: 1000,
        store: false,
        instructions,
        input: JSON.stringify({ requestId: job.requestId, snapshot: job.snapshot }),
        text: {
          format: {
            type: 'json_schema',
            name: 'autopsy_x_advisory_assessment',
            strict: true,
            schema,
          },
        },
      }),
    });
    const data = await upstream.json().catch(() => ({}));
    if (!upstream.ok) {
      throw new Error(data?.error?.message || `OpenAI API returned HTTP ${upstream.status}.`);
    }
    if (data?.status && data.status !== 'completed') {
      throw new Error(`OpenAI response status was ${data.status}.`);
    }
    const parsed = JSON.parse(extractOpenAiOutputText(data));
    job.assessment = validateOpenAiAssessment(parsed, job);
    job.status = 'completed';
    job.completedAtMs = Date.now();
    job.updatedAtMs = job.completedAtMs;
    await persistOpenAiJobJournal();
  } catch (error) {
    job.status = 'failed';
    job.error = String(error?.message || 'OpenAI advisory request failed.').slice(0, 500);
    job.completedAtMs = Date.now();
    job.updatedAtMs = job.completedAtMs;
    try { await persistOpenAiJobJournal(); }
    catch (persistError) { console.error('OpenAI advisory failure-state persistence failed:', persistError.message); }
  }
}


function dispatchOpenAiJobs() {
  while (openAiActiveJobs < OPENAI_ACTIVE_MAX) {
    const next = [...openAiJobs.values()].find(job => job.status === 'queued');
    if (!next) return;
    openAiActiveJobs += 1;
    void runOpenAiAdvisory(next).finally(() => {
      openAiActiveJobs = Math.max(0, openAiActiveJobs - 1);
      dispatchOpenAiJobs();
    });
  }
}

function pruneOpenAiJobs(now = Date.now()) {
  for (const [id, job] of openAiJobs) {
    const terminal = job.status === 'completed' || job.status === 'failed';
    if (terminal && now - job.createdAtMs > OPENAI_JOB_TTL_MS) openAiJobs.delete(id);
  }
  while (openAiJobs.size >= OPENAI_JOB_MAX) {
    const oldestTerminal = [...openAiJobs.entries()].find(([, job]) =>
      job.status === 'completed' || job.status === 'failed');
    if (!oldestTerminal) break;
    openAiJobs.delete(oldestTerminal[0]);
  }
}
function analysisRateLimit(req, res, next) {
  const key = req.ip || 'unknown';
  const now = Date.now();
  const hits = (analyzeHits.get(key) || []).filter(t => now - t < 60_000);
  if (hits.length >= 12) return res.status(429).json({ error: 'Analysis rate limit reached. Try again shortly.' });
  hits.push(now); analyzeHits.set(key, hits); next();
}

// In-memory only — restarts clear it. This is a bridge, not a database.
const state = {
  symbols: {}, // upper symbol -> {symbol, bid, ask, dom, receivedAt}
  account: null, // {balance, equity, margin, freeMargin, currency, leverage, type, receivedAt}
  portfolio: null, // last authenticated EA snapshot: broker account, configured symbols and open positions
  macroEvidence: {}, // upper symbol -> timestamped, authenticated observations
};

let tradeEventJournalReady = false;
let tradeEventJournal = { schemaVersion: 1, events: [], keys: {} };
let tradeEventWriteQueue = Promise.resolve();
const TRADE_EVENT_JOURNAL_MAX_EVENTS = 50000;
const TRADE_EVENT_BATCH_MAX = 128;

async function initializeTradeEventJournal() {
  if (!isAbsolute(TRADE_EVENT_JOURNAL_PATH) || TRADE_EVENT_JOURNAL_PERSISTENCE_ACK !== 'CONFIRMED') {
    console.warn('FLIPDEMON trade-event journal disabled: require an absolute persistent path and TRADE_EVENT_JOURNAL_PERSISTENCE_ACK=CONFIRMED after verifying durable storage.');
    return;
  }
  try {
    await mkdir(dirname(TRADE_EVENT_JOURNAL_PATH), { recursive: true });
    try {
      const stored = JSON.parse(await readFile(TRADE_EVENT_JOURNAL_PATH, 'utf8'));
      if (!stored || stored.schemaVersion !== 1 || !Array.isArray(stored.events) || stored.events.length > TRADE_EVENT_JOURNAL_MAX_EVENTS ||
          !stored.keys || typeof stored.keys !== 'object' || Array.isArray(stored.keys)) throw new Error('Stored trade-event journal schema is invalid.');
      const rebuilt = Object.create(null);
      for (const event of stored.events) {
        const key = `${event.terminalId}:${event.sessionId}:${event.eventId}`;
        if (rebuilt[key] || !validateTradeEvent(event, Date.now(), true)) throw new Error('Stored trade-event journal contains invalid or duplicate events.');
        rebuilt[key] = true;
      }
      tradeEventJournal = { schemaVersion: 1, events: stored.events, keys: rebuilt };
    } catch (error) {
      if (error.code !== 'ENOENT') throw error;
      await persistTradeEventJournal(tradeEventJournal);
    }
    tradeEventJournalReady = true;
    console.log('FLIPDEMON persistent trade-event journal initialized.');
  } catch (error) {
    tradeEventJournalReady = false;
    console.error('FLIPDEMON trade-event journal initialization failed:', error.message);
  }
}

async function persistTradeEventJournal(candidate) {
  const temporaryPath = TRADE_EVENT_JOURNAL_PATH + '.' + process.pid + '.tmp';
  const file = await open(temporaryPath, 'w', 0o600);
  try {
    await file.writeFile(JSON.stringify(candidate), { encoding: 'utf8' });
    await file.sync();
  } finally {
    await file.close();
  }
  await rename(temporaryPath, TRADE_EVENT_JOURNAL_PATH);

  // Persist the directory entry as well as the file contents where the host
  // filesystem supports directory fsync. Acknowledgement follows this step.
  let directory;
  try {
    directory = await open(dirname(TRADE_EVENT_JOURNAL_PATH), 'r');
    await directory.sync();
  } catch (error) {
    if (!['EINVAL', 'ENOTSUP', 'EISDIR', 'EPERM'].includes(error.code)) throw error;
  } finally {
    if (directory) await directory.close();
  }
}

function validateTradeEvent(event, now = Date.now(), stored = false) {
  // Terminal-local and broker-server clocks can legitimately differ from UTC.
  // Their provenance is retained; allow bounded clock-zone skew, while estimated
  // timestamps remain subject to the tighter one-minute future check.
  const maxFutureSkewMs = event && [0, 1].includes(event.timeSource) ? 24 * 60 * 60 * 1000 : 60000;
  if (!event || typeof event !== 'object' || Array.isArray(event) ||
      event.schemaVersion !== 1 || typeof event.terminalId !== 'string' || event.terminalId.length < 1 || event.terminalId.length > 128 ||
      typeof event.sessionId !== 'string' || event.sessionId.length < 1 || event.sessionId.length > 128 ||
      !Number.isSafeInteger(event.eventId) || event.eventId <= 0 ||
      typeof event.eventType !== 'string' || !/^(DECISION|ROUTE_PLAN|ORDER_SUBMITTED|BROKER_ACK|DEAL_PARTIAL|DEAL_FILLED|ORDER_CANCEL_REQUESTED|ORDER_CANCELLED|ORDER_REJECTED|ORDER_EXPIRED|ORDER_AMBIGUOUS|POSITION_CLOSED|MARKOUT|QUEUE_OVERFLOW)$/.test(event.eventType) ||
      !Number.isSafeInteger(event.eventTimeMsc) || event.eventTimeMsc <= 0 || event.eventTimeMsc > now + maxFutureSkewMs ||
      ![0, 1, 2].includes(event.timeSource) ||
      typeof event.symbol !== 'string' || (event.symbol !== '' && !/^[A-Za-z0-9._-]{2,32}$/.test(event.symbol)) ||
      typeof event.magic !== 'string' || !/^\d{1,24}$/.test(event.magic) ||
      !Number.isInteger(event.direction) || ![-1, 0, 1].includes(event.direction) ||
      !Number.isInteger(event.orderType) ||
      !Number.isFinite(event.requestedVolume) || event.requestedVolume < 0 ||
      !Number.isFinite(event.confirmedVolume) || event.confirmedVolume < 0 ||
      !Number.isFinite(event.requestedPrice) || !Number.isFinite(event.fillPrice) ||
      !Number.isFinite(event.bid) || !Number.isFinite(event.ask) ||
      !Number.isFinite(event.pointSize) || event.pointSize < 0 ||
      !Number.isFinite(event.tickSize) || event.tickSize < 0 ||
      !Number.isSafeInteger(event.retcode) || event.retcode < 0 ||
      !Number.isSafeInteger(event.retcodeExternal) || event.retcodeExternal < 0 ||
      !Number.isInteger(event.reasonCode) ||
      !Number.isSafeInteger(event.receivedAtMs || now)) return false;
  for (const field of ['decisionId', 'intentId', 'campaignId']) {
    if (typeof event[field] !== 'string' || event[field].length > 160) return false;
  }
  for (const field of ['orderTicket', 'dealTicket', 'positionIdentifier']) {
    if (typeof event[field] !== 'string' || !/^\d{1,24}$/.test(event[field])) return false;
  }
  if (stored && (!Number.isSafeInteger(event.receivedAtMs) || event.receivedAtMs <= 0 || event.receivedAtMs > now + 60000)) return false;
  return true;
}

const MACRO_EVIDENCE_TYPES = new Set([
  'interest_differential',
  'commercial_cot',
  'quarterly_shift',
  'seasonality',
]);
const MACRO_EVIDENCE_MAX_AGE_MS = 14 * 24 * 60 * 60 * 1000;
const MACRO_MIN_COMPLETED_SAMPLES = 8;
let macroEvidenceReady = false;

async function initializeMacroEvidence() {
  if (!isAbsolute(MACRO_EVIDENCE_PATH) || MACRO_EVIDENCE_PERSISTENCE_ACK !== 'CONFIRMED') {
    console.warn('AUTOPSY X macro evidence storage disabled: require an absolute persistent path and MACRO_EVIDENCE_PERSISTENCE_ACK=CONFIRMED after verifying durable storage.');
    return;
  }
  try {
    await mkdir(dirname(MACRO_EVIDENCE_PATH), { recursive: true });
    try {
      const stored = JSON.parse(await readFile(MACRO_EVIDENCE_PATH, 'utf8'));
      const validationError = validateStoredMacroEvidence(stored);
      if (validationError) throw new Error(validationError);
      state.macroEvidence = stored;
    } catch (error) {
      if (error.code !== 'ENOENT') throw error;
      await writeFile(MACRO_EVIDENCE_PATH, '{}', { flag: 'wx' });
    }
    macroEvidenceReady = true;
    console.log('AUTOPSY X macro evidence persistent store initialized.');
  } catch (error) {
    macroEvidenceReady = false;
    console.error('AUTOPSY X macro evidence store initialization failed:', error.message);
  }
}

async function persistMacroEvidence(candidate) {
  const temporaryPath = MACRO_EVIDENCE_PATH + '.' + process.pid + '.tmp';
  await writeFile(temporaryPath, JSON.stringify(candidate), { encoding: 'utf8', mode: 0o600 });
  await rename(temporaryPath, MACRO_EVIDENCE_PATH);
}

function validateMacroEvidence(symbol, observations, now = Date.now()) {
  if (typeof symbol !== 'string' || !/^[A-Za-z0-9._-]{2,32}$/i.test(symbol)) {
    return 'symbol must be a valid market symbol.';
  }
  if (!Array.isArray(observations) || observations.length < 1 || observations.length > 4) {
    return 'observations must contain between one and four evidence records.';
  }
  const seen = new Set();
  for (const item of observations) {
    if (!item || typeof item !== 'object' || !MACRO_EVIDENCE_TYPES.has(item.type)) {
      return 'Each observation must use a supported macro evidence type.';
    }
    if (seen.has(item.type)) return 'Duplicate macro evidence types are not allowed.';
    seen.add(item.type);
    if (typeof item.source !== 'string' || !item.source.trim() || item.source.length > 160) {
      return 'Each observation requires a source label of 1 to 160 characters.';
    }
    if (!Number.isInteger(item.direction) || ![-1, 0, 1].includes(item.direction)) {
      return 'direction must be -1, 0, or 1.';
    }
    if (typeof item.confidence !== 'number' || !Number.isFinite(item.confidence) ||
        item.confidence < 0 || item.confidence > 100) {
      return 'confidence must be a finite number from 0 to 100.';
    }
    if (!Number.isSafeInteger(item.observationAtMs) ||
        !Number.isSafeInteger(item.publicationAtMs) ||
        item.observationAtMs <= 0 || item.publicationAtMs <= 0 ||
        item.observationAtMs > item.publicationAtMs ||
        item.publicationAtMs > now ||
        now - item.publicationAtMs > MACRO_EVIDENCE_MAX_AGE_MS) {
      return 'Observation/publication timestamps are invalid, future-dated, or stale.';
    }
    if (item.type === 'quarterly_shift' || item.type === 'seasonality') {
      // A completed historical period must have ended no later than the
      // observation itself, not merely before the server received this payload.
      // Otherwise a future period can be mislabelled as completed evidence.
      if (!Number.isSafeInteger(item.periodEndAtMs) || item.periodEndAtMs <= 0 ||
          item.periodEndAtMs > item.observationAtMs ||
          item.periodEndAtMs > item.publicationAtMs ||
          item.periodEndAtMs > now ||
          !Number.isInteger(item.sampleCount) ||
          item.sampleCount < MACRO_MIN_COMPLETED_SAMPLES) {
        return 'Quarterly and seasonal evidence require a period completed by observation/publication time and at least eight samples.';
      }
    }
  }
  return null;
}

function validateStoredMacroEvidence(stored, now = Date.now()) {
  if (!stored || typeof stored !== 'object' || Array.isArray(stored)) {
    return 'Stored macro evidence root must be an object.';
  }
  for (const [symbol, record] of Object.entries(stored)) {
    if (typeof symbol !== 'string' || symbol !== symbol.toUpperCase() ||
        !record || typeof record !== 'object' || Array.isArray(record) ||
        record.symbol !== symbol ||
        !Number.isSafeInteger(record.receivedAtMs) ||
        record.receivedAtMs <= 0 || record.receivedAtMs > now ||
        now - record.receivedAtMs > MACRO_EVIDENCE_MAX_AGE_MS ||
        !record.observations || typeof record.observations !== 'object' ||
        Array.isArray(record.observations)) {
      return 'Stored macro evidence contains an invalid or stale symbol record.';
    }
    const observations = Object.entries(record.observations);
    if (observations.length < 1 || observations.length > 4) {
      return 'Stored macro evidence must contain one to four observations per symbol.';
    }
    for (const [category, item] of observations) {
      if (!item || item.type !== category ||
          !Number.isSafeInteger(item.receivedAtMs) ||
          item.receivedAtMs < item.publicationAtMs ||
          item.receivedAtMs > record.receivedAtMs ||
          item.receivedAtMs > now) {
        return 'Stored macro evidence contains an invalid observation receipt timestamp or category.';
      }
      const validationError = validateMacroEvidence(symbol, [item], now);
      if (validationError) return validationError;
    }
  }
  return null;
}

function requireBridgeKey(req, res, next) {
  if (!BRIDGE_KEY) {
    return res.status(503).json({ error: 'Bridge authentication is not configured. Protected endpoints remain unavailable.' });
  }
  const supplied = Buffer.from(req.get('x-bridge-key') || '');
  const expected = Buffer.from(BRIDGE_KEY);
  if (supplied.length !== expected.length || !timingSafeEqual(supplied, expected)) {
    return res.status(401).json({ error: 'Invalid or missing x-bridge-key header.' });
  }
  next();
}

app.get('/health', (req, res) => {
  const telemetryAgeMs = state.portfolio
    ? Math.max(0, Date.now() - state.portfolio.receivedAtMs)
    : null;
  res.set('Cache-Control', 'no-store');
  res.json({
    ok: true,
    hasAnthropicKey: Boolean(ANTHROPIC_API_KEY),
    openAiReady: Boolean(OPENAI_API_KEY && OPENAI_MODEL && openAiJobJournalReady),
    bridgeAuthReady: Boolean(BRIDGE_KEY),
    mt5TelemetryReceived: telemetryAgeMs !== null,
    mt5TelemetryFresh: telemetryAgeMs !== null && telemetryAgeMs <= 15000,
    telemetryAgeMs,
    riskCoordinatorReady: Boolean(riskLedger && RISK_COORDINATOR_KEY),
    macroEvidenceReady
  });
});

// Matches the frontend's pollBridgeOnce()/renderBridgeTicker() shape.
// Protected by the same bridge key used for ingest and analysis requests.

app.get('/state', requireBridgeKey, (req, res) => {
  const ages = Object.values(state.symbols).map((s) => Date.now() - (s.receivedAt || 0));
  const staleness_ms = ages.length ? Math.min(...ages) : null;
  res.json({ symbols: state.symbols, account: state.account, portfolio: state.portfolio, macroEvidence: state.macroEvidence, staleness_ms });
});

// Read only the requested symbol's macro observations. The consumer must still
// validate timestamps, provenance and category-specific requirements locally.
app.get('/macro/:symbol', requireBridgeKey, (req, res) => {
  const symbol = String(req.params.symbol || '').toUpperCase();
  if (!/^[A-Za-z0-9._-]{2,32}$/.test(symbol)) {
    return res.status(400).json({ error: 'Invalid market symbol.' });
  }
  const record = state.macroEvidence[symbol];
  if (!record) return res.status(404).json({ error: 'No macro evidence is available for this symbol.' });
  return res.json({
    ok: true,
    symbol,
    receivedAtMs: record.receivedAtMs,
    observations: record.observations,
  });
});

// Atomic account-wide MT5 telemetry snapshot. This endpoint is observational only.
// Ticket and POSITION_IDENTIFIER values are decimal strings to preserve full ulong precision.
app.post('/ingest/portfolio', requireBridgeKey, (req, res) => {
  const payload = req.body || {};
  const now = Date.now();
  const { schemaVersion, terminalId, publishedAtMs, account, symbols, positions } = payload;
  const finiteNonNegative = value => typeof value === 'number' && Number.isFinite(value) && value >= 0;
  const ticketString = value => typeof value === 'string' && /^\d{1,24}$/.test(value);
  if (schemaVersion !== 1 || typeof terminalId !== 'string' || terminalId.length < 1 || terminalId.length > 128 ||
      !Number.isSafeInteger(publishedAtMs) || publishedAtMs <= 0 || publishedAtMs > now + 60000 || now - publishedAtMs > 15000 ||
      !account || typeof account !== 'object' || Array.isArray(account) ||
      typeof account.login !== 'string' || !/^\d{1,24}$/.test(account.login) ||
      typeof account.server !== 'string' || account.server.length < 1 || account.server.length > 128 ||
      !finiteNonNegative(account.balance) || !finiteNonNegative(account.equity) ||
      !finiteNonNegative(account.margin) || !finiteNonNegative(account.freeMargin) ||
      typeof account.currency !== 'string' || account.currency.length > 16 ||
      !Array.isArray(symbols) || symbols.length < 1 || symbols.length > 100 ||
      !Array.isArray(positions)) {
    return res.status(400).json({ error: 'Invalid or stale MT5 portfolio snapshot envelope.' });
  }
  const seenSymbols = new Set();
  for (const item of symbols) {
    if (!item || typeof item !== 'object' || Array.isArray(item) ||
        typeof item.symbol !== 'string' || !/^[A-Za-z0-9._-]{2,32}$/.test(item.symbol) ||
        seenSymbols.has(item.symbol.toUpperCase()) || !finiteNonNegative(item.bid) || item.bid <= 0 ||
        !finiteNonNegative(item.ask) || item.ask < item.bid ||
        !finiteNonNegative(item.spreadPoints) || typeof item.initialized !== 'boolean' ||
        typeof item.signalReady !== 'boolean' || typeof item.directionReady !== 'boolean' ||
        ![-1, 0, 1].includes(item.signalDirection) || ![-1, 0, 1].includes(item.trendDirection)) {
      return res.status(400).json({ error: 'Invalid or duplicate symbol telemetry row.' });
    }
    seenSymbols.add(item.symbol.toUpperCase());
  }
  const seenPositions = new Set();
  for (const item of positions) {
    if (!item || typeof item !== 'object' || Array.isArray(item) ||
        !ticketString(item.ticket) || !ticketString(item.positionIdentifier) ||
        !ticketString(item.magic) || typeof item.symbol !== 'string' || !seenSymbols.has(item.symbol.toUpperCase()) ||
        ![0, 1].includes(item.direction) || typeof item.lifecycleKnown !== 'boolean' ||
        !finiteNonNegative(item.volume) || item.volume <= 0 ||
        !finiteNonNegative(item.openPrice) || item.openPrice <= 0 ||
        !finiteNonNegative(item.currentPrice) || item.currentPrice <= 0 ||
        !Number.isFinite(item.profit) || !Number.isFinite(item.swap) ||
        !finiteNonNegative(item.stopLoss) || !finiteNonNegative(item.takeProfit) ||
        !Number.isSafeInteger(item.openedAtMs) || item.openedAtMs <= 0 || item.openedAtMs > publishedAtMs) {
      return res.status(400).json({ error: 'Invalid broker position telemetry row.' });
    }
    if (item.lifecycleKnown) {
      if (typeof item.campaignId !== 'string' || item.campaignId.length < 1 || item.campaignId.length > 160 ||
          typeof item.setupId !== 'string' || item.setupId.length < 1 || item.setupId.length > 160 ||
          typeof item.entryModel !== 'string' || item.entryModel.length > 128 ||
          typeof item.entryReason !== 'string' || item.entryReason.length > 512 ||
          !finiteNonNegative(item.entryConfidence) || item.entryConfidence > 100 ||
          !finiteNonNegative(item.entryBuyScore) || !finiteNonNegative(item.entrySellScore) ||
          !finiteNonNegative(item.initialStop) || !finiteNonNegative(item.initialTarget)) {
        return res.status(400).json({ error: 'Broker position campaign metadata is invalid or incomplete.' });
      }
    } else if (item.campaignId !== '' || item.setupId !== '') {
      return res.status(400).json({ error: 'Unverified broker positions cannot claim campaign or setup identity.' });
    }
    const identity = item.positionIdentifier;
    if (seenPositions.has(identity)) return res.status(400).json({ error: 'Duplicate POSITION_IDENTIFIER in broker snapshot.' });
    seenPositions.add(identity);
  }
  const snapshot = {
    schemaVersion, terminalId, publishedAtMs,
    account: { ...account }, symbols: symbols.map(item => ({ ...item })),
    positions: positions.map(item => ({ ...item })),
    receivedAtMs: now,
  };
  state.portfolio = snapshot;
  state.account = {
    balance: account.balance, equity: account.equity, margin: account.margin,
    freeMargin: account.freeMargin, currency: account.currency,
    leverage: account.leverage, type: account.type, receivedAt: now,
  };
  for (const item of symbols) {
    state.symbols[item.symbol.toUpperCase()] = {
      symbol: item.symbol, bid: item.bid, ask: item.ask,
      dom: null, receivedAt: now,
    };
  }
  return res.json({ ok: true, receivedAtMs: now, symbols: symbols.length, positions: positions.length });
});

// Durable, authenticated execution-event ingress. The bridge records observations only;
// it has no trade authority. Idempotency is terminal + session + monotonically assigned event ID.
app.post('/ingest/events', requireBridgeKey, async (req, res) => {
  if (!tradeEventJournalReady) return res.status(503).json({ error: 'Persistent trade-event storage is not configured. Event ingestion remains disabled.' });
  const { terminalId, events } = req.body || {};
  if (typeof terminalId !== 'string' || terminalId.length < 1 || terminalId.length > 128 ||
      !Array.isArray(events) || events.length < 1 || events.length > TRADE_EVENT_BATCH_MAX) {
    return res.status(400).json({ error: 'Invalid trade-event batch envelope.' });
  }
  const now = Date.now();
  const incoming = [];
  const batchKeys = new Set();
  for (const event of events) {
    const candidate = { ...event, terminalId };
    const key = `${terminalId}:${candidate.sessionId}:${candidate.eventId}`;
    if (!validateTradeEvent(candidate, now) || batchKeys.has(key)) {
      return res.status(400).json({ error: 'Trade-event record is invalid or duplicated within the batch.' });
    }
    batchKeys.add(key);
    incoming.push({ ...candidate, receivedAtMs: now });
  }
  const commitBatch = async () => {
    const unseen = incoming.filter(event => !tradeEventJournal.keys[terminalId + ':' + event.sessionId + ':' + event.eventId]);
    if (unseen.length === 0) {
      return { status: 200, body: { ok: true, accepted: 0, duplicates: incoming.length, total: tradeEventJournal.events.length } };
    }
    if (tradeEventJournal.events.length + unseen.length > TRADE_EVENT_JOURNAL_MAX_EVENTS) {
      return { status: 507, body: { error: 'Trade-event journal capacity reached. No events were committed; operator retention action required.' } };
    }
    const candidate = {
      schemaVersion: 1,
      events: [...tradeEventJournal.events, ...unseen],
      keys: { ...tradeEventJournal.keys },
    };
    for (const event of unseen) candidate.keys[terminalId + ':' + event.sessionId + ':' + event.eventId] = true;
    await persistTradeEventJournal(candidate);
    tradeEventJournal = candidate;
    return {
      status: 200,
      body: { ok: true, accepted: unseen.length, duplicates: incoming.length - unseen.length, total: candidate.events.length },
    };
  };

  // Serialize concurrent writers so each atomic replacement includes every
  // previously acknowledged batch. A failed write does not poison the queue.
  const pendingCommit = tradeEventWriteQueue.then(commitBatch, commitBatch);
  tradeEventWriteQueue = pendingCommit.then(() => undefined, () => undefined);
  try {
    const committed = await pendingCommit;
    return res.status(committed.status).json(committed.body);
  } catch (error) {
    return res.status(503).json({ error: 'Trade events could not be committed to persistent storage. Retry the same event IDs.' });
  }
});

app.get('/events', requireBridgeKey, (req, res) => {
  if (!tradeEventJournalReady) return res.status(503).json({ error: 'Persistent trade-event storage is not configured.' });
  const offset = req.query.offset === undefined ? 0 : Number(req.query.offset);
  const limit = req.query.limit === undefined ? 100 : Number(req.query.limit);
  if (!Number.isSafeInteger(offset) || offset < 0 || !Number.isInteger(limit) || limit < 1 || limit > 500) {
    return res.status(400).json({ error: 'offset must be a non-negative integer and limit must be between 1 and 500.' });
  }
  const events = tradeEventJournal.events.slice(offset, offset + limit);
  return res.json({ ok: true, events, nextOffset: offset + events.length, total: tradeEventJournal.events.length });
});

// Push a price tick in from an EA/script: { symbol, bid, ask, dom? }
app.post('/ingest/tick', requireBridgeKey, (req, res) => {
  const { symbol, bid, ask, dom } = req.body || {};
  if (!symbol || typeof bid !== 'number' || typeof ask !== 'number') {
    return res.status(400).json({ error: 'symbol (string), bid (number), and ask (number) are required.' });
  }
  const upper = String(symbol).toUpperCase();
  state.symbols[upper] = { symbol: upper, bid, ask, dom: dom || null, receivedAt: Date.now() };
  res.json({ ok: true });
});

// Push account info in from an EA/script: { balance, equity, margin, freeMargin, currency, leverage, type }
app.post('/ingest/account', requireBridgeKey, (req, res) => {
  const { balance, equity, margin, freeMargin, currency, leverage, type } = req.body || {};
  if (typeof balance !== 'number' || typeof equity !== 'number') {
    return res.status(400).json({ error: 'balance (number) and equity (number) are required.' });
  }
  state.account = { balance, equity, margin, freeMargin, currency, leverage, type, receivedAt: Date.now() };
  res.json({ ok: true });
});

// Authenticated, timestamped macro evidence ingress. This stores observations for
// review only; it does not grant the bridge or macro feed any order/exit authority.
app.post('/ingest/macro', requireBridgeKey, async (req, res) => {
  if (!macroEvidenceReady) {
    return res.status(503).json({ error: 'Persistent macro evidence storage is not configured. Observation ingestion remains disabled.' });
  }
  const { symbol, observations } = req.body || {};
  const now = Date.now();
  const validationError = validateMacroEvidence(symbol, observations, now);
  if (validationError) return res.status(400).json({ error: validationError });

  const upper = symbol.toUpperCase();
  const candidate = structuredClone(state.macroEvidence);
  const existing = candidate[upper]?.observations || {};
  for (const item of observations) {
    existing[item.type] = { ...item, source: item.source.trim(), receivedAtMs: now };
  }
  candidate[upper] = { symbol: upper, observations: existing, receivedAtMs: now };
  try {
    await persistMacroEvidence(candidate);
  } catch (error) {
    return res.status(503).json({ error: 'Macro evidence could not be committed to persistent storage. Existing records remain unchanged.' });
  }
  state.macroEvidence = candidate;
  return res.json({ ok: true, symbol: upper, accepted: observations.length, receivedAtMs: now });
});

// Distributed FLIPDEMON account-risk coordinator. This ledger is separate from the
// dashboard's in-memory state and requires its own key plus persistent storage.
function requireRiskCoordinator(req, res, next) {
  if (!riskLedger || !RISK_COORDINATOR_KEY) {
    return res.status(503).json({ error: 'Distributed risk coordinator is not configured with persistent storage and a dedicated key.' });
  }
  const supplied = req.get('x-risk-coordinator-key') || '';
  const expected = Buffer.from(RISK_COORDINATOR_KEY);
  const candidate = Buffer.from(supplied);
  if (candidate.length !== expected.length || !timingSafeEqual(candidate, expected)) {
    return res.status(401).json({ error: 'Invalid or missing risk coordinator key.' });
  }
  next();
}

function riskError(res, error) {
  if (error instanceof RiskLedgerError) {
    return res.status(error.status).json({ error: error.message, code: error.code });
  }
  console.error('FLIPDEMON risk ledger operation failed:', error.message);
  return res.status(503).json({ error: 'Risk ledger operation failed. New entries must remain blocked.' });
}

app.post('/risk/reconcile', requireRiskCoordinator, (req, res) => {
  try { return res.json(riskLedger.reconcile(req.body || {})); }
  catch (error) { return riskError(res, error); }
});

app.post('/risk/snapshot', requireRiskCoordinator, (req, res) => {
  try { return res.json(riskLedger.reservationSnapshot(req.body || {})); }
  catch (error) { return riskError(res, error); }
});

app.post('/risk/reservations', requireRiskCoordinator, (req, res) => {
  try { return res.json(riskLedger.reservationSnapshot(req.body || {})); }
  catch (error) { return riskError(res, error); }
});

app.post('/risk/reserve', requireRiskCoordinator, (req, res) => {
  try { return res.json(riskLedger.reserve(req.body || {})); }
  catch (error) { return riskError(res, error); }
});

app.post('/risk/release', requireRiskCoordinator, (req, res) => {
  try { return res.json(riskLedger.release(req.body || {})); }
  catch (error) { return riskError(res, error); }
});

app.post('/risk/settle', requireRiskCoordinator, (req, res) => {
  try { return res.json(riskLedger.settle(req.body || {})); }
  catch (error) { return riskError(res, error); }
});


/*
 * OpenAI advisory queue. The EA submits a small closed-bar snapshot and polls
 * by request ID. The upstream model call runs in the bridge, never in MT5's
 * tick or trade-transaction callbacks. Results are advisory only.
 */
app.post('/ai/submit', requireBridgeKey, analysisRateLimit, async (req, res) => {
  if (!OPENAI_API_KEY || !OPENAI_MODEL) {
    return res.status(503).json({ error: 'OpenAI advisory is not configured. Set OPENAI_API_KEY and OPENAI_MODEL on the bridge host.' });
  }
  const validationError = validateOpenAiSnapshot(req.body || {});
  if (validationError) return res.status(400).json({ error: validationError });
  if (!openAiJobJournalReady) {
    return res.status(503).json({ error: 'OpenAI advisory persistence is unavailable. Configure a verified durable job journal before accepting requests.' });
  }
  const { requestId, snapshot } = req.body;
  pruneOpenAiJobs();
  const existing = openAiJobs.get(requestId);
  if (existing) return res.status(202).json({ accepted: true, requestId, status: existing.status });
  if (openAiJobs.size >= OPENAI_JOB_MAX) {
    return res.status(503).json({ error: 'OpenAI advisory queue is full. Retry after an existing job completes.' });
  }
  const job = {
    requestId,
    snapshot,
    publishedAtMs: req.body.publishedAtMs,
    status: 'queued',
    createdAtMs: Date.now(),
    updatedAtMs: Date.now(),
    completedAtMs: null,
    assessment: null,
    error: null,
  };
  openAiJobs.set(requestId, job);
  try { await persistOpenAiJobJournal(); }
  catch (error) {
    openAiJobs.delete(requestId);
    return res.status(503).json({ error: 'OpenAI advisory journal could not durably accept this request.' });
  }
  dispatchOpenAiJobs();
  return res.status(202).json({ accepted: true, requestId, status: 'queued' });
});

app.get('/ai/result/:requestId', requireBridgeKey, (req, res) => {
  const requestId = String(req.params.requestId || '');
  if (!/^[A-Za-z0-9._:-]{16,128}$/.test(requestId)) {
    return res.status(400).json({ error: 'Invalid OpenAI advisory request ID.' });
  }
  pruneOpenAiJobs();
  const job = openAiJobs.get(requestId);
  if (!job) return res.status(404).json({ error: 'OpenAI advisory request is unknown or expired.' });
  return res.json({
    requestId: job.requestId,
    status: job.status,
    createdAtMs: job.createdAtMs,
    updatedAtMs: job.updatedAtMs,
    completedAtMs: job.completedAtMs,
    assessment: job.assessment,
    error: job.error,
    authority: 'ADVISORY_ONLY',
  });
});

// Proxies to Claude so the API key never reaches the browser.
// Body: { system, prompt, useSearch }
app.post('/analyze', requireBridgeKey, analysisRateLimit, async (req, res) => {
  if (!ANTHROPIC_API_KEY) {
    return res.status(500).json({ error: 'Server has no ANTHROPIC_API_KEY configured.' });
  }
  const { system, prompt, useSearch } = req.body || {};
  if (!system || !prompt) {
    return res.status(400).json({ error: 'system and prompt are required.' });
  }

  try {
    const upstream = await fetch('https://api.anthropic.com/v1/messages', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-api-key': ANTHROPIC_API_KEY,
        'anthropic-version': '2023-06-01',
      },
      body: JSON.stringify({
        model: MODEL,
        max_tokens: 1000,
        system,
        messages: [{ role: 'user', content: prompt }],
        ...(useSearch ? { tools: [{ type: 'web_search_20250305', name: 'web_search' }] } : {}),
      }),
    });

    const data = await upstream.json();
    if (!upstream.ok) {
      return res.status(upstream.status).json({ error: data?.error?.message || 'Upstream Anthropic API error.' });
    }
    res.json(data);
  } catch (err) {
    res.status(502).json({ error: 'Failed to reach Anthropic API: ' + err.message });
  }
});

await initializeMacroEvidence();
await initializeTradeEventJournal();
await initializeOpenAiJobJournal();
if (openAiJobJournalReady) dispatchOpenAiJobs();

app.listen(PORT, HOST, () => {
  console.log(`AUTOPSY X bridge listening on http://${HOST}:${PORT}`);
  console.log(`Anthropic key configured: ${Boolean(ANTHROPIC_API_KEY)}`);
  console.log(`Bridge key configured: ${Boolean(BRIDGE_KEY)}`);
  console.log(`OpenAI advisory job journal ready: ${openAiJobJournalReady}`);
});

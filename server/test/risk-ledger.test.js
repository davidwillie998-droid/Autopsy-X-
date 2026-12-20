import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { openRiskLedger, RiskLedgerError } from '../risk-ledger.js';

function fixture(options = {}) {
  const dir = mkdtempSync(join(tmpdir(), 'ax-risk-ledger-'));
  const path = join(dir, 'risk.sqlite');
  let now = 1_800_000_000_000;
  const clock = () => now;
  const ledger = openRiskLedger(path, { clock, ...options });
  let ledgerClosed = false;
  const base = {
    login: '12345678', server: 'Broker-Live',
    equity: 10000, existingRiskMoney: 0, survivalBudgetMoney: 200,
    snapshotAtMs: now, snapshotId: 'snapshot-0001',
  };
  return {
    ledger, path, base, setNow(value) { now = value; },
    closeLedger() { if (!ledgerClosed) { ledger.close(); ledgerClosed = true; } },
    close() { this.closeLedger(); rmSync(dir, { recursive: true, force: true }); },
  };
}

function expectCode(fn, code) {
  assert.throws(fn, error => error instanceof RiskLedgerError && error.code === code);
}

test('invalidates legacy percentage caps until a fresh monetary survival budget arrives', () => {
  const dir = mkdtempSync(join(tmpdir(), 'ax-risk-ledger-migration-'));
  const path = join(dir, 'risk.sqlite');
  const now = 1_800_000_000_000;
  const legacy = new DatabaseSync(path);
  legacy.exec(`
    CREATE TABLE risk_account_snapshots (
      account_key TEXT PRIMARY KEY, login TEXT NOT NULL, server TEXT NOT NULL,
      equity REAL NOT NULL CHECK (equity > 0),
      broker_risk_money REAL NOT NULL CHECK (broker_risk_money >= 0),
      hard_cap_money REAL NOT NULL CHECK (hard_cap_money >= 0),
      max_stop_risk_percent REAL NOT NULL DEFAULT 10.0
        CHECK (max_stop_risk_percent >= 0.05 AND max_stop_risk_percent <= 100.0),
      snapshot_at_ms INTEGER NOT NULL, snapshot_id TEXT NOT NULL, updated_at_ms INTEGER NOT NULL
    );
  `);
  legacy.prepare(`INSERT INTO risk_account_snapshots
    (account_key,login,server,equity,broker_risk_money,hard_cap_money,
     max_stop_risk_percent,snapshot_at_ms,snapshot_id,updated_at_ms)
    VALUES (?,?,?,?,?,?,?,?,?,?)`).run(
      '12345678@broker-live','12345678','Broker-Live',10000,0,1000,10,
      now,'legacy-10-percent',now);
  legacy.close();

  const ledger = openRiskLedger(path, { clock: () => now });
  try {
    const result = ledger.reconcile({
      login: '12345678', server: 'Broker-Live', equity: 10000,
      existingRiskMoney: 0, survivalBudgetMoney: 200,
      snapshotAtMs: now + 1, snapshotId: 'migrated-fixed-cap',
    });
    assert.equal(result.survivalBudgetMoney, 200);
    assert.equal(result.hardCapMoney, 200);
    expectCode(() => ledger.reconcile({
      login: '12345678', server: 'Broker-Live', equity: 10000,
      existingRiskMoney: 0, survivalBudgetMoney: 200,
      snapshotAtMs: now + 2, snapshotId: 'legacy-10-percent',
    }), 'SNAPSHOT_ID_REUSE');
  } finally {
    ledger.close();
    rmSync(dir, { recursive: true, force: true });
  }
});

test('reservation snapshot reports broker exposure and every active reservation in account currency', () => {
  const f = fixture();
  const second = openRiskLedger(f.path, { clock: () => f.base.snapshotAtMs });
  try {
    f.ledger.reconcile({ ...f.base, existingRiskMoney: 35 });
    f.ledger.reserve({ ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'snapshot-reserve-0001', riskMoney: 40 });
    second.reserve({ ...f.base, instanceId: 'terminal-b',
      idempotencyKey: 'snapshot-reserve-0002', riskMoney: 25 });
    const snapshot = f.ledger.reservationSnapshot(f.base);
    assert.equal(snapshot.ok, true);
    assert.equal(snapshot.accountKey, '12345678@broker-live');
    assert.equal(snapshot.brokerRiskMoney, 35);
    assert.equal(snapshot.survivalBudgetMoney, 200);
    assert.equal(snapshot.totalReservedRiskMoney, 65);
    assert.equal(snapshot.activeReservationCount, 2);
    assert.equal(snapshot.remainingRiskMoney, 100);
    assert.equal(snapshot.fresh, true);
  } finally { second.close(); f.close(); }
});

test('reservation snapshot keeps expired unresolved claims committed and rejects stale snapshots', () => {
  const f = fixture({ reservationTtlMs: 5000, maxSnapshotAgeMs: 15000 });
  try {
    f.ledger.reconcile(f.base);
    f.ledger.reserve({ ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'snapshot-expired-0001', riskMoney: 80 });
    f.setNow(f.base.snapshotAtMs + 6000);
    const refreshed = { ...f.base, snapshotAtMs: f.base.snapshotAtMs + 6000,
      snapshotId: 'snapshot-after-expiry', existingRiskMoney: 10 };
    f.ledger.reconcile(refreshed);
    const snapshot = f.ledger.reservationSnapshot(refreshed);
    assert.equal(snapshot.totalReservedRiskMoney, 80);
    assert.equal(snapshot.remainingRiskMoney, 110);
    f.setNow(f.base.snapshotAtMs + 22000);
    expectCode(() => f.ledger.reservationSnapshot(refreshed), 'STALE_BROKER_SNAPSHOT');
  } finally { f.close(); }
});

test('reservation snapshot fails closed when no account snapshot exists', () => {
  const f = fixture();
  try {
    expectCode(() => f.ledger.reservationSnapshot(f.base), 'NO_BROKER_SNAPSHOT');
  } finally { f.close(); }
});

test('returns active reservations with exact symbol and campaign intent attribution', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    const reservation = f.ledger.reserve({ ...f.base, instanceId: 'terminal-attribution',
      idempotencyKey: 'attribution-entry-0001', symbol: 'XAUUSD',
      intentId: 'campaign-intent-0001', riskMoney: 45 });
    const snapshot = f.ledger.reservationSnapshot(f.base);
    assert.equal(snapshot.allReservationsAttributed, true);
    assert.equal(snapshot.unattributedReservationCount, 0);
    assert.equal(snapshot.activeReservations.length, 1);
    assert.equal(snapshot.activeReservations[0].reservationId, reservation.reservationId);
    assert.equal(snapshot.activeReservations[0].instanceId, 'terminal-attribution');
    assert.equal(snapshot.activeReservations[0].intentId, 'campaign-intent-0001');
    assert.equal(snapshot.activeReservations[0].symbol, 'XAUUSD');
    assert.equal(snapshot.activeReservations[0].riskMoney, 45);
  } finally { f.close(); }
});

test('keeps legacy reservations explicitly unattributed instead of inferring symbol ownership', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    f.ledger.reserve({ ...f.base, instanceId: 'terminal-legacy',
      idempotencyKey: 'legacy-reservation-0001', riskMoney: 20 });
    const snapshot = f.ledger.reservationSnapshot(f.base);
    assert.equal(snapshot.allReservationsAttributed, false);
    assert.equal(snapshot.unattributedReservationCount, 1);
    assert.equal(snapshot.activeReservations[0].symbol, null);
    assert.equal(snapshot.activeReservations[0].intentId, null);
  } finally { f.close(); }
});

test('binds legacy reservation metadata idempotently and rejects conflicting identity', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    const input = { ...f.base, instanceId: 'terminal-attribution',
      idempotencyKey: 'attribution-retry-0001', riskMoney: 30 };
    const first = f.ledger.reserve(input);
    const bound = f.ledger.reserve({ ...input, symbol: 'XAUUSD', intentId: 'intent-retry-0001' });
    assert.equal(bound.duplicate, true);
    assert.equal(bound.reservationId, first.reservationId);
    assert.throws(() => f.ledger.reserve({ ...input, symbol: 'GBPJPY', intentId: 'intent-retry-0001' }),
      error => error instanceof RiskLedgerError && error.code === 'IDEMPOTENCY_KEY_CONFLICT');
    const snapshot = f.ledger.reservationSnapshot(f.base);
    assert.equal(snapshot.allReservationsAttributed, true);
    assert.equal(snapshot.activeReservations[0].symbol, 'XAUUSD');
  } finally { f.close(); }
});

test('rejects partial reservation attribution metadata', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    assert.throws(() => f.ledger.reserve({ ...f.base, instanceId: 'terminal-attribution',
      idempotencyKey: 'attribution-partial-0001', symbol: 'XAUUSD', riskMoney: 10 }),
    error => error instanceof RiskLedgerError && error.code === 'INVALID_RESERVATION_ATTRIBUTION');
  } finally { f.close(); }
});

test('preserves old active reservations during the monetary-policy schema migration', () => {
  const dir = mkdtempSync(join(tmpdir(), 'ax-risk-ledger-attribution-migration-'));
  const path = join(dir, 'risk.sqlite');
  const now = 1_800_000_000_000;
  const legacy = new DatabaseSync(path);
  legacy.exec(`
    CREATE TABLE risk_account_snapshots (
      account_key TEXT PRIMARY KEY, login TEXT NOT NULL, server TEXT NOT NULL,
      equity REAL NOT NULL CHECK (equity > 0),
      broker_risk_money REAL NOT NULL CHECK (broker_risk_money >= 0),
      hard_cap_money REAL NOT NULL CHECK (hard_cap_money >= 0),
      max_stop_risk_percent REAL NOT NULL DEFAULT 10.0,
      snapshot_at_ms INTEGER NOT NULL, snapshot_id TEXT NOT NULL, updated_at_ms INTEGER NOT NULL
    );
    CREATE TABLE risk_reservations (
      reservation_id TEXT PRIMARY KEY, account_key TEXT NOT NULL REFERENCES risk_account_snapshots(account_key),
      instance_id TEXT NOT NULL, idempotency_key TEXT NOT NULL, risk_money REAL NOT NULL,
      status TEXT NOT NULL, expires_at_ms INTEGER NOT NULL, created_at_ms INTEGER NOT NULL,
      updated_at_ms INTEGER NOT NULL, UNIQUE (account_key, idempotency_key)
    );
  `);
  legacy.prepare(`INSERT INTO risk_account_snapshots
    (account_key,login,server,equity,broker_risk_money,hard_cap_money,max_stop_risk_percent,snapshot_at_ms,snapshot_id,updated_at_ms)
    VALUES (?,?,?,?,?,?,?,?,?,?)`).run(
      '12345678@broker-live','12345678','Broker-Live',10000,0,1000,10,now,'legacy-snapshot',now);
  legacy.prepare(`INSERT INTO risk_reservations
    (reservation_id,account_key,instance_id,idempotency_key,risk_money,status,expires_at_ms,created_at_ms,updated_at_ms)
    VALUES (?,?,?,?,?,'active',?,?,?)`).run(
      'legacy-reservation-id','12345678@broker-live','terminal-old','legacy-reservation-key',35,
      now + 60000,now - 1000,now - 1000);
  legacy.close();

  const ledger = openRiskLedger(path, { clock: () => now });
  try {
    const snapshot = ledger.reservationSnapshot({
      login: '12345678', server: 'Broker-Live',
    });
    assert.equal(snapshot.activeReservationCount, 1);
    assert.equal(snapshot.totalReservedRiskMoney, 35);
    assert.equal(snapshot.allReservationsAttributed, false);
    assert.equal(snapshot.unattributedReservationCount, 1);
    assert.equal(snapshot.activeReservations[0].reservationId, 'legacy-reservation-id');
    assert.equal(snapshot.activeReservations[0].symbol, null);
    assert.equal(snapshot.activeReservations[0].intentId, null);
  } finally {
    ledger.close();
    rmSync(dir, { recursive: true, force: true });
  }
});

test('requires a fresh broker snapshot before any reservation', () => {
  const f = fixture();
  try {
    expectCode(() => f.ledger.reserve({ ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-00000001', riskMoney: 10 }), 'NO_BROKER_SNAPSHOT');
  } finally { f.close(); }
});

test('reconciles broker risk against the adaptive monetary survival budget', () => {
  const f = fixture();
  try {
    const result = f.ledger.reconcile({ ...f.base, existingRiskMoney: 30 });
    assert.equal(result.survivalBudgetMoney, 200);
    assert.equal(result.hardCapMoney, 200);
    assert.equal(result.withinCap, true);
  } finally { f.close(); }
});

test('accepts a recalculated cash survival budget without tying it to an equity percentage', () => {
  const f = fixture();
  try {
    const first = f.ledger.reconcile({ ...f.base, survivalBudgetMoney: 73.25 });
    assert.equal(first.survivalBudgetMoney, 73.25);
    assert.equal(first.hardCapMoney, 73.25);
    f.setNow(f.base.snapshotAtMs + 1);
    const reduced = f.ledger.reconcile({ ...f.base,
      survivalBudgetMoney: 12.5,
      snapshotAtMs: f.base.snapshotAtMs + 1,
      snapshotId: 'snapshot-reduced-budget-0002',
    });
    assert.equal(reduced.survivalBudgetMoney, 12.5);
    assert.equal(reduced.withinCap, true);
    const reservation = f.ledger.reserve({
      ...f.base,
      snapshotAtMs: f.base.snapshotAtMs + 1,
      snapshotId: 'snapshot-reduced-budget-0002',
      instanceId: 'terminal-adaptive-budget',
      idempotencyKey: 'adaptive-budget-0001',
      riskMoney: 12.5,
    });
    assert.equal(reservation.ok, true);
    expectCode(() => f.ledger.reserve({
      ...f.base,
      snapshotAtMs: f.base.snapshotAtMs + 1,
      snapshotId: 'snapshot-reduced-budget-0002',
      instanceId: 'terminal-adaptive-budget-2',
      idempotencyKey: 'adaptive-budget-0002',
      riskMoney: 0.01,
    }), 'ACCOUNT_RISK_BUDGET_EXCEEDED');
  } finally { f.close(); }
});

test('rejects legacy percentage fields instead of accepting policy changes', () => {
  const f = fixture();
  try {
    expectCode(() => f.ledger.reconcile({ ...f.base, maxStopRiskPercent: 10.0 }),
      'LEGACY_PERCENT_POLICY_REJECTED');
    const result = f.ledger.reconcile(f.base);
    assert.equal(result.survivalBudgetMoney, 200);
    assert.equal(result.hardCapMoney, 200);
    const first = f.ledger.reserve({ ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'fixed-cap-entry-0001', riskMoney: 150 });
    assert.equal(first.ok, true);
    expectCode(() => f.ledger.reserve({ ...f.base, instanceId: 'terminal-b',
      idempotencyKey: 'fixed-cap-entry-0002', riskMoney: 51 }), 'ACCOUNT_RISK_BUDGET_EXCEEDED');
  } finally { f.close(); }
});

test('rejects legacy percentage policy while a reservation is unresolved', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    f.ledger.reserve({ ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'policy-lock-0001', riskMoney: 50 });
    f.setNow(f.base.snapshotAtMs + 1);
    expectCode(() => f.ledger.reconcile({ ...f.base, maxStopRiskPercent: 10.0,
      snapshotAtMs: f.base.snapshotAtMs + 1, snapshotId: 'policy-change-0002' }),
    'LEGACY_PERCENT_POLICY_REJECTED');
  } finally { f.close(); }
});

test('rejects all legacy percentage budget fields', () => {
  const f = fixture();
  try {
    for (const value of [0, -1, 1.99, 2.01, 10.0, 100.01, Number.NaN]) {
      expectCode(() => f.ledger.reconcile({ ...f.base, maxStopRiskPercent: value }),
        'LEGACY_PERCENT_POLICY_REJECTED');
    }
  } finally { f.close(); }
});

test('rejects stale and out-of-order broker snapshots', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    expectCode(() => f.ledger.reconcile({ ...f.base, snapshotAtMs: f.base.snapshotAtMs - 1,
      snapshotId: 'snapshot-old' }), 'OUT_OF_ORDER_SNAPSHOT');
    expectCode(() => f.ledger.reconcile({ ...f.base, snapshotAtMs: f.base.snapshotAtMs,
      snapshotId: 'snapshot-other' }), 'OUT_OF_ORDER_SNAPSHOT');
  } finally { f.close(); }
});

test('rejects a previously accepted snapshot ID when replayed with a newer timestamp', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    f.setNow(f.base.snapshotAtMs + 10);
    expectCode(() => f.ledger.reconcile({ ...f.base,
      snapshotAtMs: f.base.snapshotAtMs + 1,
    }), 'SNAPSHOT_ID_REUSE');
    const latest = f.ledger.reconcile({ ...f.base,
      snapshotAtMs: f.base.snapshotAtMs + 2,
      snapshotId: 'snapshot-0002',
    });
    assert.equal(latest.duplicate, false);
  } finally { f.close(); }
});

test('rejects a previously accepted snapshot ID when broker exposure changes', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    expectCode(() => f.ledger.reconcile({ ...f.base, existingRiskMoney: 25 }),
      'SNAPSHOT_ID_REUSE');
  } finally { f.close(); }
});

test('accepts a legitimate new snapshot ID with a newer timestamp', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    f.setNow(f.base.snapshotAtMs + 1);
    const result = f.ledger.reconcile({ ...f.base,
      snapshotAtMs: f.base.snapshotAtMs + 1,
      snapshotId: 'snapshot-0002',
      existingRiskMoney: 12,
    });
    assert.equal(result.ok, true);
    assert.equal(result.duplicate, false);
    assert.equal(result.snapshotId, 'snapshot-0002');
    assert.equal(result.brokerRiskMoney, 12);
  } finally { f.close(); }
});

test('an exact duplicate snapshot retry is idempotent and never rolls back the latest snapshot', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    f.setNow(f.base.snapshotAtMs + 1);
    f.ledger.reconcile({ ...f.base,
      snapshotAtMs: f.base.snapshotAtMs + 1,
      snapshotId: 'snapshot-0002',
      existingRiskMoney: 10,
    });
    const retry = f.ledger.reconcile(f.base);
    assert.equal(retry.ok, true);
    assert.equal(retry.duplicate, true);
    assert.equal(retry.snapshotId, f.base.snapshotId);
    const current = f.ledger.reservationSnapshot({
      ...f.base,
      snapshotAtMs: f.base.snapshotAtMs + 1,
      snapshotId: 'snapshot-0002',
    });
    assert.equal(current.snapshotId, 'snapshot-0002');
  } finally { f.close(); }
});

test('accepted snapshot ID history survives a ledger restart', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    f.closeLedger();
    const restarted = openRiskLedger(f.path, { clock: () => f.base.snapshotAtMs });
    try {
      const retry = restarted.reconcile(f.base);
      assert.equal(retry.duplicate, true);
      expectCode(() => restarted.reconcile({ ...f.base, existingRiskMoney: 1 }),
        'SNAPSHOT_ID_REUSE');
    } finally { restarted.close(); }
  } finally { f.close(); }
});

test('atomically counts broker exposure and every active reservation against the adaptive monetary survival budget', () => {
  const f = fixture();
  try {
    f.ledger.reconcile({ ...f.base, existingRiskMoney: 50 });
    const first = f.ledger.reserve({ ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-00000001', riskMoney: 100 });
    assert.equal(first.ok, true);
    expectCode(() => f.ledger.reserve({ ...f.base, instanceId: 'terminal-b',
      idempotencyKey: 'entry-00000002', riskMoney: 51 }), 'ACCOUNT_RISK_BUDGET_EXCEEDED');
  } finally { f.close(); }
});

test('same idempotency key returns the original active reservation, never a second one', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    const input = { ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-00000001', riskMoney: 50 };
    const first = f.ledger.reserve(input);
    const duplicate = f.ledger.reserve(input);
    assert.equal(duplicate.duplicate, true);
    assert.equal(duplicate.reservationId, first.reservationId);
    expectCode(() => f.ledger.reserve({ ...input, riskMoney: 51 }), 'IDEMPOTENCY_KEY_CONFLICT');
  } finally { f.close(); }
});

test('separate ledger connections share reservations through the same persistent database', () => {
  const f = fixture();
  const second = openRiskLedger(f.path, { clock: () => 1_800_000_000_000 });
  try {
    f.ledger.reconcile(f.base);
    f.ledger.reserve({ ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-00000001', riskMoney: 150 });
    expectCode(() => second.reserve({ ...f.base, instanceId: 'terminal-b',
      idempotencyKey: 'entry-00000002', riskMoney: 51 }), 'ACCOUNT_RISK_BUDGET_EXCEEDED');
  } finally { second.close(); f.close(); }
});

test('release requires a newer broker snapshot and the originating instance', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    const reservation = f.ledger.reserve({ ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-00000001', riskMoney: 150 });
    expectCode(() => f.ledger.release({ ...f.base, reservationId: reservation.reservationId,
      instanceId: 'terminal-a' }), 'RELEASE_REQUIRES_NEW_BROKER_SNAPSHOT');
    f.setNow(f.base.snapshotAtMs + 100);
    expectCode(() => f.ledger.release({ ...f.base, snapshotAtMs: f.base.snapshotAtMs + 100,
      snapshotId: 'snapshot-0002', reservationId: reservation.reservationId,
      instanceId: 'terminal-b' }), 'RESERVATION_OWNER_MISMATCH');
    assert.equal(f.ledger.release({ ...f.base, snapshotAtMs: f.base.snapshotAtMs + 100,
      snapshotId: 'snapshot-0002', reservationId: reservation.reservationId,
      instanceId: 'terminal-a' }).released, true);
    const next = f.ledger.reserve({ ...f.base, snapshotAtMs: f.base.snapshotAtMs + 100,
      snapshotId: 'snapshot-0002', instanceId: 'terminal-b',
      idempotencyKey: 'entry-00000002', riskMoney: 190 });
    assert.equal(next.ok, true);
  } finally { f.close(); }
});

test('repeated release after a lost response confirms the already-released terminal state', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    const reservation = f.ledger.reserve({ ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-release-retry-0001', riskMoney: 100 });
    const releasedInput = { ...f.base, snapshotAtMs: f.base.snapshotAtMs + 100,
      snapshotId: 'snapshot-release-retry-0002',
      reservationId: reservation.reservationId, instanceId: 'terminal-a' };
    const first = f.ledger.release(releasedInput);
    assert.equal(first.released, true);
    const retry = f.ledger.release(releasedInput);
    assert.deepEqual(retry, { ok: true, released: false, status: 'released' });
  } finally { f.close(); }
});

test('settlement updates broker exposure and consumes its reservation in one transaction', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    const reservation = f.ledger.reserve({ ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-00000001', riskMoney: 100 });
    f.setNow(f.base.snapshotAtMs + 100);
    const settled = f.ledger.settle({ ...f.base, snapshotAtMs: f.base.snapshotAtMs + 100,
      snapshotId: 'snapshot-0002', existingRiskMoney: 100, reservationId: reservation.reservationId, instanceId: 'terminal-a' });
    assert.equal(settled.settled, true);
    assert.equal(settled.withinCap, true);
    expectCode(() => f.ledger.release({ ...f.base, reservationId: reservation.reservationId, instanceId: 'terminal-a' }),
      'RESERVATION_ALREADY_SETTLED');
  } finally { f.close(); }
});

test('settlement rejects a newer broker snapshot that still predates the reservation', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    f.setNow(f.base.snapshotAtMs + 100);
    const reservation = f.ledger.reserve({ ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-00000001', riskMoney: 100 });
    expectCode(() => f.ledger.settle({ ...f.base,
      snapshotAtMs: f.base.snapshotAtMs + 50, snapshotId: 'snapshot-pre-order',
      reservationId: reservation.reservationId, instanceId: 'terminal-a' }),
      'POST_FILL_SNAPSHOT_NOT_NEW');
    // The failed settlement must roll back the attempted snapshot update.
    const valid = f.ledger.settle({ ...f.base,
      snapshotAtMs: f.base.snapshotAtMs + 150, snapshotId: 'snapshot-post-order',
      existingRiskMoney: 100, reservationId: reservation.reservationId, instanceId: 'terminal-a' });
    assert.equal(valid.settled, true);
  } finally { f.close(); }
});

test('settlement refuses to consume a reservation without a new post-fill broker snapshot', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    const reservation = f.ledger.reserve({ ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-00000001', riskMoney: 100 });
    expectCode(() => f.ledger.settle({ ...f.base, reservationId: reservation.reservationId, instanceId: 'terminal-a' }),
      'POST_FILL_SNAPSHOT_NOT_NEW');
  } finally { f.close(); }
});

test('settlement reports an actual broker overrun instead of hiding it', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    const reservation = f.ledger.reserve({ ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-00000001', riskMoney: 100 });
    f.setNow(f.base.snapshotAtMs + 100);
    const result = f.ledger.settle({ ...f.base, snapshotAtMs: f.base.snapshotAtMs + 100,
      snapshotId: 'snapshot-0002', existingRiskMoney: 205, reservationId: reservation.reservationId, instanceId: 'terminal-a' });
    assert.equal(result.withinCap, false);
  } finally { f.close(); }
});

test('expired reservations remain reserved until the owner explicitly resolves them', () => {
  const f = fixture({ reservationTtlMs: 5000 });
  try {
    f.ledger.reconcile(f.base);
    const original = f.ledger.reserve({ ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-00000001', riskMoney: 150 });
    f.setNow(f.base.snapshotAtMs + 6000);
    const snapshot = { ...f.base, snapshotAtMs: f.base.snapshotAtMs + 6000,
      snapshotId: 'snapshot-0002', existingRiskMoney: 0 };
    f.ledger.reconcile(snapshot);
    const replay = f.ledger.reserve({ ...snapshot, instanceId: 'terminal-a',
      idempotencyKey: 'entry-00000001', riskMoney: 150 });
    assert.equal(replay.duplicate, true);
    assert.equal(replay.reservationId, original.reservationId);
    expectCode(() => f.ledger.reserve({ ...snapshot, instanceId: 'terminal-b',
      idempotencyKey: 'entry-00000002', riskMoney: 60 }),
      'EXPIRED_RESERVATION_REQUIRES_RECONCILIATION');
    f.setNow(f.base.snapshotAtMs + 6001);
    const released = f.ledger.release({ ...snapshot,
      snapshotAtMs: f.base.snapshotAtMs + 6001,
      snapshotId: 'snapshot-0003',
      reservationId: original.reservationId, instanceId: 'terminal-a' });
    assert.equal(released.released, true);
    const next = f.ledger.reserve({ ...snapshot, snapshotAtMs: f.base.snapshotAtMs + 6001,
      snapshotId: 'snapshot-0003', instanceId: 'terminal-b',
      idempotencyKey: 'entry-00000002', riskMoney: 190 });
    assert.equal(next.ok, true);
  } finally { f.close(); }
});

test('a fresh reconciliation alone does not consume an expired reservation', () => {
  const f = fixture({ reservationTtlMs: 5000 });
  try {
    f.ledger.reconcile(f.base);
    const reservation = f.ledger.reserve({ ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-00000001', riskMoney: 150 });
    f.setNow(f.base.snapshotAtMs + 6000);
    const snapshot = { ...f.base, snapshotAtMs: f.base.snapshotAtMs + 6000,
      snapshotId: 'snapshot-0002', existingRiskMoney: 0 };
    f.ledger.reconcile(snapshot);
    expectCode(() => f.ledger.reserve({ ...snapshot, instanceId: 'terminal-b',
      idempotencyKey: 'entry-00000002', riskMoney: 190 }),
      'EXPIRED_RESERVATION_REQUIRES_RECONCILIATION');
    const replay = f.ledger.reserve({ ...snapshot, instanceId: 'terminal-a',
      idempotencyKey: 'entry-00000001', riskMoney: 150 });
    assert.equal(replay.reservationId, reservation.reservationId);
    f.setNow(f.base.snapshotAtMs + 6001);
    assert.equal(f.ledger.release({ ...snapshot,
      snapshotAtMs: f.base.snapshotAtMs + 6001, snapshotId: 'snapshot-0003',
      reservationId: reservation.reservationId, instanceId: 'terminal-a' }).released, true);
  } finally { f.close(); }
});

test('unknown expired order outcome transfers filled risk before consuming its reservation', () => {
  const f = fixture({ reservationTtlMs: 5000 });
  try {
    f.ledger.reconcile(f.base);
    const reservation = f.ledger.reserve({ ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-unknown-0001', riskMoney: 150 });
    f.setNow(f.base.snapshotAtMs + 6000);
    const snapshot = { ...f.base, snapshotAtMs: f.base.snapshotAtMs + 6000,
      snapshotId: 'snapshot-after-unknown-fill', existingRiskMoney: 150 };
    const reconciled = f.ledger.reconcile(snapshot);
    assert.equal(reconciled.ok, true);
    assert.equal(reconciled.brokerRiskMoney, 150);
    f.setNow(f.base.snapshotAtMs + 6001);
    const settled = f.ledger.settle({ ...snapshot,
      snapshotAtMs: f.base.snapshotAtMs + 6001,
      snapshotId: 'snapshot-after-unknown-fill-settle',
      reservationId: reservation.reservationId, instanceId: 'terminal-a' });
    assert.equal(settled.settled, true);
    expectCode(() => f.ledger.reserve({ ...snapshot,
      snapshotAtMs: f.base.snapshotAtMs + 6001,
      snapshotId: 'snapshot-after-unknown-fill-settle',
      instanceId: 'terminal-b', idempotencyKey: 'entry-new-0001', riskMoney: 60,
    }), 'ACCOUNT_RISK_BUDGET_EXCEEDED');
    expectCode(() => f.ledger.reserve({ ...snapshot,
      snapshotAtMs: f.base.snapshotAtMs + 6001,
      snapshotId: 'snapshot-after-unknown-fill-settle',
      instanceId: 'terminal-a', idempotencyKey: 'entry-unknown-0001', riskMoney: 150,
    }), 'IDEMPOTENCY_KEY_ALREADY_USED');
  } finally { f.close(); }
});

test('a client cannot raise the server-calculated cap by supplying extra fields', () => {
  const f = fixture();
  try {
    f.ledger.reconcile({ ...f.base, hardCapMoney: 999999 });
    expectCode(() => f.ledger.reserve({ ...f.base, hardCapMoney: 999999,
      instanceId: 'terminal-a', idempotencyKey: 'entry-00000001', riskMoney: 201 }),
      'ACCOUNT_RISK_BUDGET_EXCEEDED');
  } finally { f.close(); }
});

test('simultaneous reservations from separate Node processes cannot oversubscribe the adaptive monetary survival budget', async () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    const moduleUrl = new URL('../risk-ledger.js', import.meta.url).href;
    const workerSource = `
      import { openRiskLedger } from ${JSON.stringify(moduleUrl)};
      const input = JSON.parse(process.argv[1]);
      const ledger = openRiskLedger(input.path, { clock: () => input.now });
      try {
        const result = ledger.reserve(input.request);
        process.stdout.write(JSON.stringify({ ok: true, result }));
      } catch (error) {
        process.stdout.write(JSON.stringify({ ok: false, code: error.code ?? error.message }));
      } finally {
        ledger.close();
      }
    `;
    const { execFile } = await import('node:child_process');
    const { promisify } = await import('node:util');
    const run = promisify(execFile);
    const makeRequest = terminal => ({
      path: f.path,
      now: f.base.snapshotAtMs,
      request: { ...f.base, instanceId: terminal,
        idempotencyKey: terminal + '-entry-0001', riskMoney: 120 },
    });
    const outcomes = await Promise.all(['terminal-race-a', 'terminal-race-b'].map(async terminal => {
      const { stdout } = await run(process.execPath, ['--input-type=module', '-e', workerSource,
        JSON.stringify(makeRequest(terminal))], { timeout: 10000 });
      return JSON.parse(stdout);
    }));
    assert.equal(outcomes.filter(x => x.ok).length, 1);
    assert.equal(outcomes.filter(x => !x.ok && x.code === 'ACCOUNT_RISK_BUDGET_EXCEEDED').length, 1);
  } finally { f.close(); }
});

test('active reservations survive a ledger process restart and idempotent retry', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    const input = { ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-00000001', riskMoney: 150 };
    const original = f.ledger.reserve(input);
    f.closeLedger();
    const restarted = openRiskLedger(f.path, { clock: () => f.base.snapshotAtMs });
    try {
      const retry = restarted.reserve(input);
      assert.equal(retry.duplicate, true);
      assert.equal(retry.reservationId, original.reservationId);
      expectCode(() => restarted.reserve({ ...f.base, instanceId: 'terminal-b',
        idempotencyKey: 'entry-00000002', riskMoney: 60 }), 'ACCOUNT_RISK_BUDGET_EXCEEDED');
    } finally { restarted.close(); }
  } finally { f.close(); }
});

test('terminal recovery distinguishes an exact completed reservation from a key conflict', () => {
  const f = fixture({ reservationTtlMs: 5000 });
  try {
    f.ledger.reconcile(f.base);
    const input = { ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-recovery-0001', riskMoney: 100 };
    const reservation = f.ledger.reserve(input);
    f.setNow(f.base.snapshotAtMs + 6000);
    const snapshot = { ...f.base, snapshotAtMs: f.base.snapshotAtMs + 6000,
      snapshotId: 'snapshot-recovery-0002', existingRiskMoney: 0 };
    f.ledger.reconcile(snapshot);
    f.setNow(f.base.snapshotAtMs + 6001);
    f.ledger.release({ ...snapshot, snapshotAtMs: f.base.snapshotAtMs + 6001,
      snapshotId: 'snapshot-recovery-0003',
      reservationId: reservation.reservationId, instanceId: 'terminal-a' });
    expectCode(() => f.ledger.reserve(input), 'IDEMPOTENCY_KEY_ALREADY_USED');
    expectCode(() => f.ledger.reserve({ ...input, riskMoney: 99 }), 'IDEMPOTENCY_KEY_CONFLICT');
    expectCode(() => f.ledger.reserve({ ...input, instanceId: 'terminal-b' }), 'IDEMPOTENCY_KEY_CONFLICT');
  } finally { f.close(); }
});

test('crash before reservation leaves no server-side reservation to recover', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    const next = f.ledger.reserve({ ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-pre-crash-0001', riskMoney: 100 });
    assert.equal(next.duplicate, false);
    assert.ok(next.reservationId);
  } finally { f.close(); }
});

test('crash after commit but before response replays the same active reservation', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    const request = { ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-post-commit-0001', riskMoney: 100 };
    const committed = f.ledger.reserve(request);
    const recovered = f.ledger.reserve(request);
    assert.equal(recovered.duplicate, true);
    assert.equal(recovered.reservationId, committed.reservationId);
  } finally { f.close(); }
});

test('crash after broker submission with no fill releases only after owner verifies a fresh empty snapshot', () => {
  const f = fixture({ reservationTtlMs: 5000 });
  try {
    f.ledger.reconcile(f.base);
    const request = { ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-after-submit-0001', riskMoney: 100 };
    const committed = f.ledger.reserve(request);
    f.setNow(f.base.snapshotAtMs + 6000);
    const snapshot = { ...f.base, snapshotAtMs: f.base.snapshotAtMs + 6000,
      snapshotId: 'snapshot-no-fill-0002', existingRiskMoney: 0 };
    const reconciled = f.ledger.reconcile(snapshot);
    assert.equal(reconciled.brokerRiskMoney, 0);
    const replay = f.ledger.reserve({ ...request, ...snapshot });
    assert.equal(replay.reservationId, committed.reservationId);
    f.setNow(f.base.snapshotAtMs + 6001);
    const released = f.ledger.release({ ...snapshot,
      snapshotAtMs: f.base.snapshotAtMs + 6001,
      snapshotId: 'snapshot-no-fill-release-0003',
      reservationId: committed.reservationId, instanceId: 'terminal-a' });
    assert.equal(released.released, true);
    const next = f.ledger.reserve({ ...snapshot,
      snapshotAtMs: f.base.snapshotAtMs + 6001,
      snapshotId: 'snapshot-no-fill-release-0003',
      instanceId: 'terminal-b', idempotencyKey: 'entry-after-recovery-0001',
      riskMoney: 190,
    });
    assert.equal(next.ok, true);
  } finally { f.close(); }
});

test('crash after fill transfers broker exposure before explicit reservation settlement', () => {
  const f = fixture({ reservationTtlMs: 5000 });
  try {
    f.ledger.reconcile(f.base);
    const request = { ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-after-fill-0001', riskMoney: 100 };
    const reservation = f.ledger.reserve(request);
    f.setNow(f.base.snapshotAtMs + 6000);
    const snapshot = { ...f.base, snapshotAtMs: f.base.snapshotAtMs + 6000,
      snapshotId: 'snapshot-after-fill-0002', existingRiskMoney: 100 };
    const reconciled = f.ledger.reconcile(snapshot);
    assert.equal(reconciled.brokerRiskMoney, 100);
    f.setNow(f.base.snapshotAtMs + 6001);
    const settled = f.ledger.settle({ ...snapshot,
      snapshotAtMs: f.base.snapshotAtMs + 6001,
      snapshotId: 'snapshot-after-fill-settled-0003',
      reservationId: reservation.reservationId, instanceId: 'terminal-a' });
    assert.equal(settled.settled, true);
    expectCode(() => f.ledger.reserve({ ...snapshot,
      snapshotAtMs: f.base.snapshotAtMs + 6001,
      snapshotId: 'snapshot-after-fill-settled-0003',
      instanceId: 'terminal-b', idempotencyKey: 'entry-over-cap-0001', riskMoney: 101 }),
      'ACCOUNT_RISK_BUDGET_EXCEEDED');
  } finally { f.close(); }
});


test('expired ambiguous reservation identity remains active and blocks fresh risk', () => {
  const f = fixture({ reservationTtlMs: 5000 });
  try {
    f.ledger.reconcile(f.base);
    const request = { ...f.base, instanceId: 'terminal-a',
      idempotencyKey: 'entry-ambiguous-0001', riskMoney: 120 };
    const original = f.ledger.reserve(request);
    f.setNow(f.base.snapshotAtMs + 12000);
    const snapshot = { ...f.base, snapshotAtMs: f.base.snapshotAtMs + 12000,
      snapshotId: 'snapshot-ambiguous-still-flat', existingRiskMoney: 0 };
    f.ledger.reconcile(snapshot);
    const recovered = f.ledger.reserve({ ...request, ...snapshot });
    assert.equal(recovered.duplicate, true);
    assert.equal(recovered.reservationId, original.reservationId);
    expectCode(() => f.ledger.reserve({ ...snapshot, instanceId: 'terminal-b',
      idempotencyKey: 'entry-after-ambiguous-0001', riskMoney: 100 }),
      'EXPIRED_RESERVATION_REQUIRES_RECONCILIATION');
  } finally { f.close(); }
});


test('concurrent recovery settlement has exactly one winner across ledger processes', async () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    const reservation = f.ledger.reserve({ ...f.base, instanceId: 'terminal-recovery-a',
      idempotencyKey: 'entry-concurrent-settle-0001', riskMoney: 100 });
    f.setNow(f.base.snapshotAtMs + 100);
    const moduleUrl = new URL('../risk-ledger.js', import.meta.url).href;
    const workerSource = `
      import { openRiskLedger } from ${JSON.stringify(moduleUrl)};
      const input = JSON.parse(process.argv[1]);
      const ledger = openRiskLedger(input.path, { clock: () => input.now });
      try {
        const result = ledger.settle(input.request);
        process.stdout.write(JSON.stringify({ ok: true, result }));
      } catch (error) {
        process.stdout.write(JSON.stringify({ ok: false, code: error.code ?? error.message }));
      } finally {
        ledger.close();
      }
    `;
    const { execFile } = await import('node:child_process');
    const { promisify } = await import('node:util');
    const run = promisify(execFile);
    const outcomes = await Promise.all(['settle-race-a', 'settle-race-b'].map(async suffix => {
      const request = { ...f.base, snapshotAtMs: f.base.snapshotAtMs + 100,
        snapshotId: 'snapshot-' + suffix, existingRiskMoney: 100,
        reservationId: reservation.reservationId, instanceId: 'terminal-recovery-a' };
      const { stdout } = await run(process.execPath, ['--input-type=module', '-e', workerSource,
        JSON.stringify({ path: f.path, now: f.base.snapshotAtMs + 100, request })], { timeout: 10000 });
      return JSON.parse(stdout);
    }));
    assert.equal(outcomes.filter(x => x.ok && x.result.settled && !x.result.duplicate).length, 1);
    assert.equal(outcomes.filter(x => x.ok && x.result.settled && x.result.duplicate).length, 1);
  } finally { f.close(); }
});


test('transient reconciliation failure and lost reserve response recover with one reservation', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    const request = { ...f.base, instanceId: 'terminal-retry-a',
      idempotencyKey: 'entry-transient-retry-0001', riskMoney: 100 };
    // Server commits, but model the terminal losing the HTTP response.
    const committed = f.ledger.reserve(request);
    assert.ok(committed.reservationId);

    // A transient retry may fail before reserve is reached. The next timer
    // attempt publishes a newer snapshot and replays the exact original key.
    f.setNow(f.base.snapshotAtMs + 100);
    const fresh = { ...f.base, snapshotAtMs: f.base.snapshotAtMs + 100,
      snapshotId: 'snapshot-transient-retry-0002' };
    const reconciled = f.ledger.reconcile(fresh);
    assert.equal(reconciled.ok, true);
    const retry = f.ledger.reserve({ ...request, ...fresh });
    assert.equal(retry.duplicate, true);
    assert.equal(retry.reservationId, committed.reservationId);
  } finally { f.close(); }
});

test('lost settlement response is resolved by repeated recovery without duplicate settlement', () => {
  const f = fixture();
  try {
    f.ledger.reconcile(f.base);
    const request = { ...f.base, instanceId: 'terminal-settle-retry',
      idempotencyKey: 'entry-settle-retry-0001', riskMoney: 100 };
    const reservation = f.ledger.reserve(request);
    f.setNow(f.base.snapshotAtMs + 100);
    const filledSnapshot = { ...f.base, snapshotAtMs: f.base.snapshotAtMs + 100,
      snapshotId: 'snapshot-filled-settle-0002', existingRiskMoney: 100 };
    // Settlement commits, but the terminal loses the response.
    const settled = f.ledger.settle({ ...filledSnapshot,
      reservationId: reservation.reservationId, instanceId: request.instanceId });
    assert.equal(settled.settled, true);

    // On the next recovery timer, replay settlement for the exact reservation.
    // The server acknowledges the already-committed terminal state without
    // applying a second settlement transition.
    f.setNow(f.base.snapshotAtMs + 200);
    const recoverySnapshot = { ...f.base, snapshotAtMs: f.base.snapshotAtMs + 200,
      snapshotId: 'snapshot-settle-recovery-0003', existingRiskMoney: 100 };
    expectCode(() => f.ledger.settle({ ...recoverySnapshot,
      reservationId: reservation.reservationId, instanceId: 'different-terminal' }),
      'RESERVATION_OWNER_MISMATCH');
    const replay = f.ledger.settle({ ...recoverySnapshot,
      reservationId: reservation.reservationId, instanceId: request.instanceId });
    assert.equal(replay.ok, true);
    assert.equal(replay.settled, true);
    assert.equal(replay.duplicate, true);
    assert.equal(replay.status, 'settled');
    expectCode(() => f.ledger.reserve({ ...request, ...recoverySnapshot }),
      'IDEMPOTENCY_KEY_ALREADY_USED');
    assert.equal(f.ledger.reconcile({ ...recoverySnapshot,
      snapshotAtMs: recoverySnapshot.snapshotAtMs + 1,
      snapshotId: 'snapshot-settle-recovery-0004' }).withinCap, true);
  } finally { f.close(); }
});

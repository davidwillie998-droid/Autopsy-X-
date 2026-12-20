import { randomUUID } from 'node:crypto';
import { Database } from 'node:sqlite';
import { isAbsolute } from 'node:path';


export class RiskLedgerError extends Error {
  constructor(status, code, message) {
    super(message);
    this.status = status;
    this.code = code;
  }
}

function fail(status, code, message) {
  throw new RiskLedgerError(status, code, message);
}

function finiteNumber(value, name, { min = 0, exclusive = false } = {}) {
  if (typeof value !== 'number' || !Number.isFinite(value) ||
      (exclusive ? value <= min : value < min)) {
    fail(400, 'INVALID_' + name.toUpperCase(), `${name} must be a finite number ${exclusive ? 'greater than' : 'at least'} ${min}.`);
  }
  return value;
}

function accountIdentity(input) {
  const login = String(input?.login ?? '').trim();
  const server = String(input?.server ?? '').trim();
  if (!/^\d{1,24}$/.test(login) || !server || server.length > 128) {
    fail(400, 'INVALID_ACCOUNT_IDENTITY', 'A numeric MT5 login and broker server name are required.');
  }
  return { login, server, accountKey: `${login}@${server.toLowerCase()}` };
}

function snapshotFields(input, now, maxAgeMs) {
  const equity = finiteNumber(input?.equity, 'equity', { min: 0, exclusive: true });
  const brokerRiskMoney = finiteNumber(input?.existingRiskMoney, 'existingRiskMoney');
  if (Object.prototype.hasOwnProperty.call(input || {}, 'maxStopRiskPercent')) {
    fail(400, 'LEGACY_PERCENT_POLICY_REJECTED',
      'Percentage-based account caps are retired. Supply adaptive monetary survivalBudgetMoney.');
  }
  const survivalBudgetMoney = finiteNumber(input?.survivalBudgetMoney, 'survivalBudgetMoney');
  const snapshotAtMs = finiteNumber(input?.snapshotAtMs, 'snapshotAtMs', { min: 0, exclusive: true });
  const snapshotId = String(input?.snapshotId ?? '').trim();
  if (!snapshotId || snapshotId.length > 160) fail(400, 'INVALID_SNAPSHOT_ID', 'A non-empty snapshotId of at most 160 characters is required.');
  if (snapshotAtMs > now + 5000 || now - snapshotAtMs > maxAgeMs) fail(409, 'STALE_BROKER_SNAPSHOT', 'Broker exposure snapshot is stale or has a future timestamp.');
  return { equity, brokerRiskMoney, survivalBudgetMoney, hardCapMoney: survivalBudgetMoney, snapshotAtMs, snapshotId };
}

function transaction(db, callback) {
  db.exec('BEGIN IMMEDIATE');
  try {
    const result = callback();
    db.exec('COMMIT');
    return result;
  } catch (error) {
    try { db.exec('ROLLBACK'); } catch {}
    throw error;
  }
}

export function openRiskLedger(path, {
  clock = () => Date.now(),
  maxSnapshotAgeMs = 15000,
  reservationTtlMs = 60000,
} = {}) {
  if (typeof path !== 'string' || !path || path === ':memory:' || !isAbsolute(path)) {
    throw new Error('RISK_LEDGER_PATH must be an absolute path to a persistent SQLite file, not an in-memory or relative database.');
  }
  if (!Number.isInteger(maxSnapshotAgeMs) || maxSnapshotAgeMs < 1000 ||
      !Number.isInteger(reservationTtlMs) || reservationTtlMs < 5000) {
    throw new Error('Invalid risk ledger timing configuration.');
  }

  const db = new Database(path);
  db.exec('PRAGMA journal_mode = WAL; PRAGMA synchronous = FULL; PRAGMA busy_timeout = 5000; PRAGMA foreign_keys = ON;');
  db.exec(`
    CREATE TABLE IF NOT EXISTS risk_account_snapshots (
      account_key TEXT PRIMARY KEY, login TEXT NOT NULL, server TEXT NOT NULL,
      equity REAL NOT NULL CHECK (equity > 0), broker_risk_money REAL NOT NULL CHECK (broker_risk_money >= 0),
      hard_cap_money REAL NOT NULL CHECK (hard_cap_money >= 0),
      snapshot_at_ms INTEGER NOT NULL, snapshot_id TEXT NOT NULL, updated_at_ms INTEGER NOT NULL
    );
    CREATE TABLE IF NOT EXISTS risk_reservations (
      reservation_id TEXT PRIMARY KEY, account_key TEXT NOT NULL REFERENCES risk_account_snapshots(account_key),
      instance_id TEXT NOT NULL, idempotency_key TEXT NOT NULL, risk_money REAL NOT NULL CHECK (risk_money > 0),
      status TEXT NOT NULL CHECK (status IN ('active','released','settled','expired')),
      expires_at_ms INTEGER NOT NULL, created_at_ms INTEGER NOT NULL, updated_at_ms INTEGER NOT NULL,
      UNIQUE (account_key, idempotency_key)
    );
  `);
  const reservationColumns = db.prepare('PRAGMA table_info(risk_reservations)').all();
  if (!reservationColumns.some(column => column.name === 'symbol')) db.exec("ALTER TABLE risk_reservations ADD COLUMN symbol TEXT NOT NULL DEFAULT ''");
  if (!reservationColumns.some(column => column.name === 'intent_id')) db.exec("ALTER TABLE risk_reservations ADD COLUMN intent_id TEXT NOT NULL DEFAULT ''");

  const snapshotColumns = db.prepare('PRAGMA table_info(risk_account_snapshots)').all();
  if (snapshotColumns.some(column => column.name === 'max_stop_risk_percent')) {
    db.exec('PRAGMA foreign_keys = OFF');
    db.exec('BEGIN IMMEDIATE');
    try {
      db.exec(`
        CREATE TABLE risk_account_snapshots_v2 (
          account_key TEXT PRIMARY KEY, login TEXT NOT NULL, server TEXT NOT NULL,
          equity REAL NOT NULL CHECK (equity > 0), broker_risk_money REAL NOT NULL CHECK (broker_risk_money >= 0),
          hard_cap_money REAL NOT NULL CHECK (hard_cap_money >= 0),
          snapshot_at_ms INTEGER NOT NULL, snapshot_id TEXT NOT NULL, updated_at_ms INTEGER NOT NULL
        );
        INSERT INTO risk_account_snapshots_v2
          SELECT account_key,login,server,equity,broker_risk_money,0,snapshot_at_ms,snapshot_id,updated_at_ms
          FROM risk_account_snapshots;
        CREATE TABLE risk_reservations_v2 (
          reservation_id TEXT PRIMARY KEY, account_key TEXT NOT NULL REFERENCES risk_account_snapshots_v2(account_key),
          instance_id TEXT NOT NULL, idempotency_key TEXT NOT NULL, risk_money REAL NOT NULL CHECK (risk_money > 0),
          status TEXT NOT NULL CHECK (status IN ('active','released','settled','expired')),
          expires_at_ms INTEGER NOT NULL, created_at_ms INTEGER NOT NULL, updated_at_ms INTEGER NOT NULL,
          symbol TEXT NOT NULL DEFAULT '', intent_id TEXT NOT NULL DEFAULT '',
          UNIQUE (account_key, idempotency_key)
        );
        INSERT INTO risk_reservations_v2
          SELECT reservation_id,account_key,instance_id,idempotency_key,risk_money,status,expires_at_ms,created_at_ms,updated_at_ms,symbol,intent_id
          FROM risk_reservations;
        DROP TABLE risk_reservations;
        DROP TABLE risk_account_snapshots;
        ALTER TABLE risk_account_snapshots_v2 RENAME TO risk_account_snapshots;
        ALTER TABLE risk_reservations_v2 RENAME TO risk_reservations;
      `);
      db.exec('CREATE INDEX IF NOT EXISTS idx_risk_reservations_active ON risk_reservations(account_key,status,expires_at_ms)');
      db.exec('COMMIT');
    } catch (error) {
      try { db.exec('ROLLBACK'); } catch {}
      throw error;
    } finally { db.exec('PRAGMA foreign_keys = ON'); }
  } else {
    db.exec('CREATE INDEX IF NOT EXISTS idx_risk_reservations_active ON risk_reservations(account_key,status,expires_at_ms)');
  }

  db.exec(`
    CREATE TABLE IF NOT EXISTS risk_snapshot_history (
      account_key TEXT NOT NULL, snapshot_id TEXT NOT NULL,
      snapshot_at_ms INTEGER NOT NULL, equity REAL NOT NULL CHECK (equity > 0),
      broker_risk_money REAL NOT NULL CHECK (broker_risk_money >= 0),
      hard_cap_money REAL NOT NULL CHECK (hard_cap_money >= 0),
      accepted_at_ms INTEGER NOT NULL,
      PRIMARY KEY (account_key, snapshot_id)
    );
    INSERT OR IGNORE INTO risk_snapshot_history
      (account_key,snapshot_id,snapshot_at_ms,equity,broker_risk_money,hard_cap_money,accepted_at_ms)
    SELECT account_key,snapshot_id,snapshot_at_ms,equity,broker_risk_money,hard_cap_money,updated_at_ms
      FROM risk_account_snapshots;
  `);

  const getSnapshot = db.prepare('SELECT * FROM risk_account_snapshots WHERE account_key = ?');
  const getHistoricalSnapshot = db.prepare(`
    SELECT * FROM risk_snapshot_history WHERE account_key = ? AND snapshot_id = ?
  `);
  const insertHistoricalSnapshot = db.prepare(`
    INSERT INTO risk_snapshot_history
      (account_key,snapshot_id,snapshot_at_ms,equity,broker_risk_money,hard_cap_money,accepted_at_ms)
    VALUES (?,?,?,?,?,?,?)
  `);
  const insertSnapshot = db.prepare(`
    INSERT INTO risk_account_snapshots
      (account_key, login, server, equity, broker_risk_money, hard_cap_money, snapshot_at_ms, snapshot_id, updated_at_ms)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    ON CONFLICT(account_key) DO UPDATE SET
      login=excluded.login, server=excluded.server, equity=excluded.equity,
      broker_risk_money=excluded.broker_risk_money, hard_cap_money=excluded.hard_cap_money,
      snapshot_at_ms=excluded.snapshot_at_ms, snapshot_id=excluded.snapshot_id,
      updated_at_ms=excluded.updated_at_ms
  `);

  function storeSnapshot(identity, input, now) {
    const fields = snapshotFields(input, now, maxSnapshotAgeMs);
    const historical = getHistoricalSnapshot.get(identity.accountKey, fields.snapshotId);
    if (historical) {
      const exactMatch = fields.snapshotAtMs === historical.snapshot_at_ms &&
        fields.equity === historical.equity &&
        fields.brokerRiskMoney === historical.broker_risk_money &&
        fields.hardCapMoney === historical.hard_cap_money;
      if (!exactMatch) {
        fail(409, 'SNAPSHOT_ID_REUSE',
          'A previously accepted snapshotId cannot be reused with a different timestamp or exposure payload.');
      }
      return { ...fields, duplicate: true };
    }

    const previous = getSnapshot.get(identity.accountKey);
    if (previous && fields.snapshotAtMs <= previous.snapshot_at_ms) {
      fail(409, 'OUT_OF_ORDER_SNAPSHOT', 'Snapshot is not newer than the last accepted broker snapshot.');
    }

    insertHistoricalSnapshot.run(identity.accountKey, fields.snapshotId,
      fields.snapshotAtMs, fields.equity, fields.brokerRiskMoney,
      fields.hardCapMoney, now);
    insertSnapshot.run(identity.accountKey, identity.login, identity.server,
      fields.equity, fields.brokerRiskMoney, fields.hardCapMoney,
      fields.snapshotAtMs, fields.snapshotId, now);
    return { ...fields, duplicate: false };
  }

  function reconcile(input) {
    const now = clock();
    const identity = accountIdentity(input);
    return transaction(db, () => {
      const snapshot = storeSnapshot(identity, input, now);
      // Reconciliation records broker exposure but never consumes an active
      // reservation. A delayed or accepted-but-not-yet-visible order can outlive
      // the lease; only explicit owner release or broker-confirmed settlement may
      // transfer/remove that reservation.
      return {
        ok: true, accountKey: identity.accountKey, snapshotId: snapshot.snapshotId,
        equity: snapshot.equity, brokerRiskMoney: snapshot.brokerRiskMoney,
        survivalBudgetMoney: snapshot.survivalBudgetMoney, hardCapMoney: snapshot.hardCapMoney,
        withinCap: snapshot.brokerRiskMoney <= snapshot.hardCapMoney + 0.01,
        duplicate: snapshot.duplicate,
      };
    });
  }

  function reservationSnapshot(input) {
    const now = clock();
    const identity = accountIdentity(input);
    return transaction(db, () => {
      const snapshot = getSnapshot.get(identity.accountKey);
      if (!snapshot) fail(409, 'NO_BROKER_SNAPSHOT', 'No broker exposure snapshot exists for this account.');
      const ageMs = now - snapshot.snapshot_at_ms;
      if (ageMs < -5000 || ageMs > maxSnapshotAgeMs) {
        fail(409, 'STALE_BROKER_SNAPSHOT', 'A fresh broker exposure snapshot is required before reading available risk capacity.');
      }
      // Expired-but-unresolved reservations remain active by design. Expiry
      // blocks new requests; it never silently releases committed risk.
      const totals = db.prepare(`
        SELECT COALESCE(SUM(risk_money),0) AS total, COUNT(*) AS count,
          SUM(CASE WHEN symbol='' OR intent_id='' THEN 1 ELSE 0 END) AS unattributed
        FROM risk_reservations WHERE account_key=? AND status='active'
      `).get(identity.accountKey);
      const activeReservations = db.prepare(`
        SELECT reservation_id, instance_id, idempotency_key, intent_id, symbol,
          risk_money, status, expires_at_ms, created_at_ms, updated_at_ms
        FROM risk_reservations WHERE account_key=? AND status='active'
        ORDER BY created_at_ms ASC, reservation_id ASC
      `).all(identity.accountKey).map(row => ({
        reservationId: row.reservation_id, instanceId: row.instance_id,
        idempotencyKey: row.idempotency_key, intentId: row.intent_id || null,
        symbol: row.symbol || null, riskMoney: Number(row.risk_money), status: row.status,
        expiresAtMs: Number(row.expires_at_ms), createdAtMs: Number(row.created_at_ms),
        updatedAtMs: Number(row.updated_at_ms),
      }));
      const totalReservedRiskMoney = Number(totals.total);
      const unattributedReservationCount = Number(totals.unattributed || 0);
      const brokerRiskMoney = Number(snapshot.broker_risk_money);
      const survivalBudgetMoney = Number(snapshot.hard_cap_money);
      const remainingRiskMoney = Math.max(0, survivalBudgetMoney -
        brokerRiskMoney - totalReservedRiskMoney);
      return {
        ok: true,
        accountKey: identity.accountKey,
        login: snapshot.login,
        server: snapshot.server,
        snapshotId: snapshot.snapshot_id,
        snapshotAtMs: snapshot.snapshot_at_ms,
        snapshotAgeMs: Math.max(0, ageMs),
        equity: Number(snapshot.equity),
        brokerRiskMoney,
        survivalBudgetMoney,
        totalReservedRiskMoney,
        activeReservationCount: Number(totals.count),
        unattributedReservationCount,
        allReservationsAttributed: unattributedReservationCount === 0,
        activeReservations,
        remainingRiskMoney,
        fresh: true,
      };
    });
  }

  function reserve(input) {
    const now = clock();
    const identity = accountIdentity(input);
    const instanceId = String(input?.instanceId ?? '').trim();
    const idempotencyKey = String(input?.idempotencyKey ?? '').trim();
    const riskMoney = finiteNumber(input?.riskMoney, 'riskMoney', { min: 0, exclusive: true });
    const symbol = String(input?.symbol ?? '').trim();
    const intentId = String(input?.intentId ?? '').trim();
    if ((symbol && (!intentId || symbol.length > 64)) || (intentId && (!symbol || intentId.length > 128))) {
      fail(400, 'INVALID_RESERVATION_ATTRIBUTION', 'symbol and intentId must be supplied together within their length limits.');
    }
    if (!instanceId || instanceId.length > 128 ||
        !/^[A-Za-z0-9._:-]{8,128}$/.test(idempotencyKey)) {
      fail(400, 'INVALID_RESERVATION_IDENTITY', 'instanceId and a unique idempotencyKey are required.');
    }

    return transaction(db, () => {
      const snapshot = getSnapshot.get(identity.accountKey);
      if (!snapshot) fail(409, 'NO_BROKER_SNAPSHOT', 'No broker exposure snapshot exists for this account.');
      if (now - snapshot.snapshot_at_ms > maxSnapshotAgeMs || snapshot.snapshot_at_ms > now + 5000) {
        fail(409, 'STALE_BROKER_SNAPSHOT', 'A fresh broker exposure snapshot is required before reserving risk.');
      }

      const prior = db.prepare('SELECT * FROM risk_reservations WHERE account_key=? AND idempotency_key=?')
        .get(identity.accountKey, idempotencyKey);
      if (prior) {
        if (prior.instance_id !== instanceId ||
            Math.abs(prior.risk_money - riskMoney) >= 0.000001 ||
            (symbol && prior.symbol && prior.symbol !== symbol) ||
            (intentId && prior.intent_id && prior.intent_id !== intentId)) {
          fail(409, 'IDEMPOTENCY_KEY_CONFLICT',
            'This idempotency key is already bound to a different terminal instance, risk amount, symbol or intent.');
        }
        if (symbol && intentId && (!prior.symbol || !prior.intent_id)) {
          db.prepare(`UPDATE risk_reservations SET symbol=?,intent_id=?,updated_at_ms=? WHERE reservation_id=? AND status='active'`)
            .run(symbol, intentId, now, prior.reservation_id);
        }
        // Expiry prevents new keys from being admitted, but it does not destroy
        // an unresolved reservation. The owner must recover the same identity,
        // then explicitly release or settle it against a fresh broker snapshot.
        if (prior.status === 'active') {
          return { ok: true, duplicate: true, reservationId: prior.reservation_id,
            expiresAtMs: prior.expires_at_ms, reservedRiskMoney: prior.risk_money };
        }
        fail(409, 'IDEMPOTENCY_KEY_ALREADY_USED',
          'This exact reservation request has already reached a terminal state.');
      }

      const expired = db.prepare(`SELECT reservation_id FROM risk_reservations
        WHERE account_key=? AND status='active' AND expires_at_ms<=? LIMIT 1`)
        .get(identity.accountKey, now);
      if (expired) fail(409, 'EXPIRED_RESERVATION_REQUIRES_RECONCILIATION',
        'An expired reservation may represent an order with an unknown outcome. Recover its original identity and resolve it against broker positions and pending orders before new risk is reserved.');

      const pending = db.prepare(`SELECT COALESCE(SUM(risk_money),0) AS total
        FROM risk_reservations WHERE account_key=? AND status='active'`)
        .get(identity.accountKey).total;
      const totalAfterReservation = snapshot.broker_risk_money + pending + riskMoney;
      if (snapshot.broker_risk_money > snapshot.hard_cap_money + 0.000001 ||
          totalAfterReservation > snapshot.hard_cap_money + 0.000001) {
        fail(409, 'ACCOUNT_RISK_BUDGET_EXCEEDED', 'Broker exposure plus active reservations would exceed the adaptive monetary survival budget.');
      }

      const reservationId = randomUUID();
      const expiresAtMs = now + reservationTtlMs;
      db.prepare(`INSERT INTO risk_reservations
        (reservation_id,account_key,instance_id,idempotency_key,risk_money,status,expires_at_ms,created_at_ms,updated_at_ms,symbol,intent_id)
        VALUES (?,?,?,?,?,'active',?,?,?,?,?)`).run(reservationId, identity.accountKey,
          instanceId, idempotencyKey, riskMoney, expiresAtMs, now, now, symbol, intentId);
      return { ok: true, duplicate: false, reservationId, expiresAtMs,
        reservedRiskMoney: riskMoney, totalReservedRiskMoney: pending + riskMoney,
        brokerRiskMoney: snapshot.broker_risk_money, survivalBudgetMoney: snapshot.hard_cap_money,
        hardCapMoney: snapshot.hard_cap_money };
    });
  }

  function release(input) {
    const now = clock();
    const identity = accountIdentity(input);
    const reservationId = String(input?.reservationId ?? '').trim();
    const instanceId = String(input?.instanceId ?? '').trim();
    if (!reservationId || !instanceId) fail(400, 'INVALID_RESERVATION_IDENTITY', 'reservationId and instanceId are required.');
    return transaction(db, () => {
      const reservation = db.prepare('SELECT * FROM risk_reservations WHERE reservation_id=? AND account_key=?')
        .get(reservationId, identity.accountKey);
      if (!reservation) fail(404, 'RESERVATION_NOT_FOUND', 'Reservation was not found for this account.');
      if (reservation.instance_id !== instanceId) fail(403, 'RESERVATION_OWNER_MISMATCH', 'Only the originating terminal instance may release this reservation.');
      if (reservation.status === 'released') return { ok: true, released: false, status: 'released' };
      if (reservation.status !== 'active') fail(409, 'RESERVATION_ALREADY_SETTLED', 'A settled or expired reservation cannot be released.');
      const snapshot = storeSnapshot(identity, input, now);
      if (snapshot.duplicate || snapshot.snapshotAtMs <= reservation.created_at_ms) {
        fail(409, 'RELEASE_REQUIRES_NEW_BROKER_SNAPSHOT', 'A fresh broker snapshot captured after the reservation is required to prove the order was not filled.');
      }
      db.prepare(`UPDATE risk_reservations SET status='released',updated_at_ms=?
        WHERE reservation_id=? AND status='active'`).run(now, reservationId);
      return { ok: true, released: true, status: 'released',
        brokerRiskMoney: snapshot.brokerRiskMoney, snapshotId: snapshot.snapshotId };
    });
  }

  function settle(input) {
    const now = clock();
    const identity = accountIdentity(input);
    const reservationId = String(input?.reservationId ?? '').trim();
    if (!reservationId) fail(400, 'INVALID_RESERVATION_ID', 'reservationId is required.');
    return transaction(db, () => {
      const reservation = db.prepare('SELECT * FROM risk_reservations WHERE reservation_id=? AND account_key=?')
        .get(reservationId, identity.accountKey);
      if (!reservation) {
        fail(404, 'RESERVATION_NOT_FOUND', 'Reservation was not found for this account.');
      }
      if (String(input?.instanceId ?? '').trim() !== reservation.instance_id) {
        fail(403, 'RESERVATION_OWNER_MISMATCH', 'Only the originating terminal instance may settle this reservation.');
      }
      if (reservation.status === 'settled') {
        // The first settlement may have committed while its HTTP response was
        // lost. A retry acknowledges the already-terminal reservation without
        // writing another snapshot or applying a second settlement transition.
        const snapshot = getSnapshot.get(identity.accountKey);
        if (!snapshot) fail(409, 'SETTLED_RESERVATION_SNAPSHOT_MISSING',
          'The settled reservation has no persisted account snapshot for acknowledgement.');
        return { ok: true, settled: true, duplicate: true, status: 'settled',
          withinCap: snapshot.broker_risk_money <= snapshot.hard_cap_money + 0.01,
          brokerRiskMoney: snapshot.broker_risk_money, survivalBudgetMoney: snapshot.hard_cap_money,
          hardCapMoney: snapshot.hard_cap_money,
          remainingRiskMoney: Math.max(0, snapshot.hard_cap_money - snapshot.broker_risk_money) };
      }
      if (reservation.status !== 'active') {
        fail(409, 'RESERVATION_NOT_ACTIVE', 'Only an active reservation can be settled. Expiry alone does not prove an order outcome.');
      }
      const snapshot = storeSnapshot(identity, input, now);
      if (snapshot.duplicate || snapshot.snapshotAtMs <= reservation.created_at_ms) {
        fail(409, 'POST_FILL_SNAPSHOT_NOT_NEW', 'Settlement requires a new broker snapshot captured after the reservation and order outcome.');
      }
      db.prepare(`UPDATE risk_reservations SET status='settled',updated_at_ms=?
        WHERE reservation_id=? AND status='active'`).run(now, reservationId);
      return { ok: true, settled: true, duplicate: false, status: 'settled',
        withinCap: snapshot.brokerRiskMoney <= snapshot.hardCapMoney + 0.01,
        brokerRiskMoney: snapshot.brokerRiskMoney, survivalBudgetMoney: snapshot.survivalBudgetMoney,
        hardCapMoney: snapshot.hardCapMoney,
        remainingRiskMoney: Math.max(0, snapshot.hardCapMoney - snapshot.brokerRiskMoney) };
    });
  }

  return {
    reconcile, reservationSnapshot, reserve, release, settle,
    close() { db.close(); },
  };
}

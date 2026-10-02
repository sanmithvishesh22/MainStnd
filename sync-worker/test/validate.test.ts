// Envelope, ownership, denylist, path, and timestamp-coercion rules.

import { describe, expect, test } from 'vitest';
import { EnvelopeError, parseEnvelope } from '../src/validate.js';
import { UID, envelope } from './util.js';

function err(fn: () => unknown): EnvelopeError {
  try {
    fn();
  } catch (e) {
    expect(e).toBeInstanceOf(EnvelopeError);
    return e as EnvelopeError;
  }
  throw new Error('expected EnvelopeError');
}

describe('envelope validation', () => {
  test('all four entity types parse with re-derived doc paths', () => {
    expect(parseEnvelope(envelope('fill_up'), UID).docPath).toBe(
      `users/${UID}/bikes/bike-1/fillUps/fill_up-1`,
    );
    expect(parseEnvelope(envelope('service_record'), UID).docPath).toBe(
      `users/${UID}/bikes/bike-1/serviceRecords/service_record-1`,
    );
    expect(parseEnvelope(envelope('document'), UID).docPath).toBe(
      `users/${UID}/bikes/bike-1/documents/document-1`,
    );
    expect(parseEnvelope(envelope('rider_metrics'), UID).docPath).toBe(
      `users/${UID}/riderMetrics/rider_metrics-1`,
    );
  });

  test('update operation is accepted (no new enqueue behavior added)', () => {
    const e = parseEnvelope(envelope('fill_up', { operation: 'update' }), UID);
    expect(e.operation).toBe('update');
  });

  test('unknown entityType → 400', () => {
    expect(err(() => parseEnvelope(envelope('pocEntity'), UID)).status).toBe(400);
    expect(err(() => parseEnvelope(envelope('bike'), UID)).status).toBe(400);
  });

  test('malformed envelopes → 400', () => {
    const cases: unknown[] = [
      null,
      [],
      {},
      envelope('fill_up', { entityId: '' }),
      envelope('fill_up', { entityId: 'a/b' }),
      envelope('fill_up', { idempotencyKey: '' }),
      envelope('fill_up', { operation: 'delete' }),
      envelope('fill_up', { payload: null }),
      envelope('fill_up', { payload: [1] }),
      envelope('fill_up', { payload: 'x' }),
      envelope('fill_up', { parentPath: '' }),
      envelope('fill_up', { parentPath: 42 }),
    ];
    for (const c of cases) expect(err(() => parseEnvelope(c, UID)).status).toBe(400);
  });

  test('ownerUid/uid/updatedAt in payload → 400', () => {
    for (const f of ['ownerUid', 'uid', 'updatedAt']) {
      const e = err(() =>
        parseEnvelope(
          envelope('fill_up', { payload: { ...envelope('fill_up').payload, [f]: 'x' } }),
          UID,
        ),
      );
      expect(e.status).toBe(400);
    }
    // rider_metrics device-clock updatedAt is rejected too (client strips it).
    expect(
      err(() =>
        parseEnvelope(
          envelope('rider_metrics', {
            payload: { fillUpsLogged: 1, servicesLogged: 0, updatedAt: '2026-09-01T00:00:00Z' },
          }),
          UID,
        ),
      ).status,
    ).toBe(400);
  });
});

describe('ownership / paths', () => {
  test('parentPath uid mismatch → 403', () => {
    expect(
      err(() =>
        parseEnvelope(envelope('fill_up', { parentPath: 'users/other/bikes/bike-1' }), UID),
      ).status,
    ).toBe(403);
    expect(
      err(() => parseEnvelope(envelope('rider_metrics', { parentPath: 'users/other' }), UID)).status,
    ).toBe(403);
  });

  test('never trusts uid-shaped fields: parentPath decides', () => {
    // Even with a matching ownerUid smuggled in the payload shape, the
    // denylist fires first — 400, never an owned write.
    expect(
      err(() =>
        parseEnvelope(
          envelope('fill_up', {
            parentPath: 'users/other/bikes/bike-1',
            payload: { ...envelope('fill_up').payload, ownerUid: UID },
          }),
          UID,
        ),
      ).status,
    ).toBe(400);
  });

  test('bikeId traversal/slashes → 400 (never leaves users/{uid}/bikes)', () => {
    const bad = [
      'users/uid-1/bikes/a/b',
      'users/uid-1/bikes/..',
      'users/uid-1/bikes/.',
      'users/uid-1/bikes/',
      'users/uid-1/bikes',
      'users/uid-1',
      'users/uid-1/bikes/bike-1/extra',
      'other/uid-1/bikes/bike-1',
    ];
    for (const p of bad) {
      expect(err(() => parseEnvelope(envelope('fill_up', { parentPath: p }), UID)).status, p).toBe(400);
    }
  });

  test('rider_metrics parent must be exactly users/{uid}', () => {
    expect(
      err(() =>
        parseEnvelope(envelope('rider_metrics', { parentPath: `users/${UID}/bikes/bike-1` }), UID),
      ).status,
    ).toBe(400);
  });
});

describe('timestamp coercion', () => {
  test('ISO strings become Firestore timestampValues', () => {
    const f = parseEnvelope(envelope('fill_up'), UID).firestoreFields;
    expect(f.get('timestamp')).toEqual({ timestampValue: '2026-09-01T08:00:00.000Z' });
    const s = parseEnvelope(envelope('service_record'), UID).firestoreFields;
    expect(s.get('serviceDate')).toEqual({ timestampValue: '2026-09-02T00:00:00.000Z' });
    const d = parseEnvelope(envelope('document'), UID).firestoreFields;
    expect(d.get('issueDate')).toEqual({ timestampValue: '2026-01-01T00:00:00.000Z' });
    expect(d.get('expiryDate')).toEqual({ timestampValue: '2027-01-01T00:00:00.000Z' });
  });

  test('invalid timestamp values fail closed → 400', () => {
    expect(
      err(() =>
        parseEnvelope(envelope('fill_up', { payload: { ...envelope('fill_up').payload, timestamp: 'not-a-date' } }), UID),
      ).status,
    ).toBe(400);
    expect(
      err(() =>
        parseEnvelope(envelope('service_record', { payload: { serviceType: 'x', odometerKm: 1, serviceDate: 123 } }), UID),
      ).status,
    ).toBe(400);
    expect(
      err(() =>
        parseEnvelope(envelope('document', { payload: { ...envelope('document').payload, expiryDate: '' } }), UID),
      ).status,
    ).toBe(400);
  });

  test('non-timestamp fields pass through with Firestore types', () => {
    const f = parseEnvelope(envelope('fill_up'), UID).firestoreFields;
    expect(f.get('litres')).toEqual({ doubleValue: 10.5 });
    expect(f.get('odometerKm')).toEqual({ integerValue: '5000' });
    expect(f.get('isFullTank')).toEqual({ booleanValue: true });
    const s = parseEnvelope(
      envelope('service_record', {
        payload: { serviceType: 'x', odometerKm: 1, serviceDate: '2026-09-02', maintenanceItems: ['oil'], workshop: null },
      }),
      UID,
    ).firestoreFields;
    expect(s.get('maintenanceItems')).toEqual({
      arrayValue: { values: [{ stringValue: 'oil' }] },
    });
    expect(s.get('workshop')).toEqual({ nullValue: null });
  });

  test('non-finite numbers fail closed', () => {
    expect(
      err(() =>
        parseEnvelope(envelope('fill_up', { payload: { ...envelope('fill_up').payload, litres: Infinity } }), UID),
      ).status,
    ).toBe(400);
  });

  test('integers past 2^53 fail closed (precision already lost in transit)', () => {
    expect(
      err(() =>
        parseEnvelope(
          envelope('fill_up', { payload: { ...envelope('fill_up').payload, odometerKm: 9007199254740993 } }),
          UID,
        ),
      ).status,
    ).toBe(400);
    // Boundary: 2^53-1 itself is safe and stored exactly.
    const f = parseEnvelope(
      envelope('fill_up', { payload: { ...envelope('fill_up').payload, odometerKm: 9007199254740991 } }),
      UID,
    ).firestoreFields;
    expect(f.get('odometerKm')).toEqual({ integerValue: '9007199254740991' });
  });

  test('pathological nesting depth fails closed instead of stack-crashing', () => {
    let deep: unknown = 'leaf';
    for (let i = 0; i < 64; i++) deep = [deep];
    expect(
      err(() =>
        parseEnvelope(
          envelope('fill_up', { payload: { ...envelope('fill_up').payload, correctedFields: deep } }),
          UID,
        ),
      ).status,
    ).toBe(400);
  });
});

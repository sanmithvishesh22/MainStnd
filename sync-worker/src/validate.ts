// Envelope validation, ownership paths, timestamp coercion, and
// Firestore REST value encoding for POST /sync/write.
//
// Ownership: parentPath is re-derived from the authenticated uid plus
// the validated bike identity — ownerUid/uid from the client are never
// trusted. Timestamp allowlist: timestamp, serviceDate, issueDate,
// expiryDate. Anything else passes through as a typed Firestore value.

export const ENTITY_TYPES = [
  'fill_up',
  'service_record',
  'document',
  'rider_metrics',
] as const;
export type EntityType = (typeof ENTITY_TYPES)[number];

const COLLECTIONS: Record<EntityType, string> = {
  fill_up: 'fillUps',
  service_record: 'serviceRecords',
  document: 'documents',
  rider_metrics: 'riderMetrics',
};

/// Payload fields that must arrive as ISO date strings and are stored
/// as Firestore timestamps. Absent fields stay absent; present-but-
/// invalid fields fail closed (400).
const TIMESTAMP_FIELDS: Record<EntityType, string[]> = {
  fill_up: ['timestamp'],
  service_record: ['serviceDate'],
  document: ['issueDate', 'expiryDate'],
  rider_metrics: [],
};

/// Client-owned identity/clock fields. Never trusted, never stored.
const DENIED_FIELDS = ['ownerUid', 'uid', 'updatedAt'] as const;

/// Deepest nested array/map the encoder descends. Real payloads nest ≤3
/// deep; beyond this is a stack-exhaustion attack inside the 64 KiB body
/// budget, failed closed as 400 rather than 500-crashing the isolate.
const MAX_VALUE_DEPTH = 32;

export class EnvelopeError extends Error {
  constructor(
    message: string,
    public readonly status: 400 | 403,
  ) {
    super(message);
    this.name = 'EnvelopeError';
  }
}

export interface ValidEnvelope {
  entityType: EntityType;
  entityId: string;
  operation: 'create' | 'update';
  payload: Record<string, unknown>;
  idempotencyKey: string;
  /** Re-derived authoritative parent, e.g. users/{uid}/bikes/{bikeId}. */
  parentPath: string;
  /** Full document path relative to the Firestore documents root. */
  docPath: string;
  /** Coerced Firestore fields (single source of truth for the write). */
  firestoreFields: Map<string, FirestoreValue>;
}

function isRecord(v: unknown): v is Record<string, unknown> {
  return typeof v === 'object' && v !== null && !Array.isArray(v);
}

/** Single path segment: non-empty, no slashes, no dot-traversal. */
function checkSegment(value: unknown, what: string): string {
  if (typeof value !== 'string' || !value) {
    throw new EnvelopeError(`${what} must be a non-empty string`, 400);
  }
  if (
    value.includes('/') ||
    value === '.' ||
    value === '..' ||
    value.includes('\\')
  ) {
    throw new EnvelopeError(`invalid ${what}`, 400);
  }
  return value;
}

export function parseEnvelope(body: unknown, uid: string): ValidEnvelope {
  if (!isRecord(body)) throw new EnvelopeError('envelope must be an object', 400);
  const { entityType, entityId, parentPath, operation, payload, idempotencyKey } =
    body;

  if (
    entityType !== 'fill_up' &&
    entityType !== 'service_record' &&
    entityType !== 'document' &&
    entityType !== 'rider_metrics'
  ) {
    throw new EnvelopeError('unknown entityType', 400);
  }
  const id = checkSegment(entityId, 'entityId');
  const key = checkSegment(idempotencyKey, 'idempotencyKey');
  if (operation !== 'create' && operation !== 'update') {
    throw new EnvelopeError('operation must be create or update', 400);
  }
  if (!isRecord(payload)) throw new EnvelopeError('payload must be an object', 400);
  if (typeof parentPath !== 'string' || !parentPath) {
    throw new EnvelopeError('parentPath must be a non-empty string', 400);
  }
  for (const f of DENIED_FIELDS) {
    if (f in payload) throw new EnvelopeError(`payload field ${f} rejected`, 400);
  }

  // Re-derive ownership from the verified uid, never from the client.
  let parent: string;
  if (entityType === 'rider_metrics') {
    if (parentPath !== `users/${uid}`) {
      throw new EnvelopeError('path mismatch', userMismatch(parentPath, uid) ? 403 : 400);
    }
    parent = `users/${uid}`;
  } else {
    const m = /^users\/([^/]+)\/bikes\/([^/]+)$/.exec(parentPath);
    if (!m || !m[1] || !m[2]) throw new EnvelopeError('invalid parentPath', 400);
    if (m[1] !== uid) throw new EnvelopeError('path mismatch', 403);
    const bikeId = checkSegment(m[2], 'bikeId');
    parent = `users/${uid}/bikes/${bikeId}`;
  }

  const fields = coercePayload(entityType, payload);
  return {
    entityType,
    entityId: id,
    operation,
    payload,
    idempotencyKey: key,
    parentPath: parent,
    docPath: `${parent}/${COLLECTIONS[entityType]}/${id}`,
    firestoreFields: fields,
  };
}

/** True when the path names a *different* user (ownership violation). */
function userMismatch(parentPath: string, uid: string): boolean {
  const m = /^users\/([^/]+)/.exec(parentPath);
  return !!m?.[1] && m[1] !== uid;
}

/** Coerces timestamp-allowlisted fields; fails closed on invalid values. */
function coercePayload(
  entityType: EntityType,
  payload: Record<string, unknown>,
): Map<string, FirestoreValue> {
  const out = new Map<string, FirestoreValue>();
  const tsFields = TIMESTAMP_FIELDS[entityType] ?? [];
  for (const [k, v] of Object.entries(payload)) {
    if (tsFields.includes(k)) {
      out.set(k, { timestampValue: parseTimestamp(k, v) });
    } else {
      out.set(k, encodeValue(v, k));
    }
  }
  return out;
}

function parseTimestamp(field: string, value: unknown): string {
  if (typeof value !== 'string' || !value) {
    throw new EnvelopeError(`invalid ${field}`, 400);
  }
  const ms = Date.parse(value);
  if (Number.isNaN(ms)) throw new EnvelopeError(`invalid ${field}`, 400);
  return new Date(ms).toISOString();
}

export interface FirestoreValue {
  stringValue?: string;
  integerValue?: string;
  doubleValue?: number;
  booleanValue?: boolean;
  timestampValue?: string;
  nullValue?: null;
  arrayValue?: { values?: FirestoreValue[] };
  mapValue?: { fields?: Record<string, FirestoreValue> };
}

function encodeValue(value: unknown, field: string, depth = 0): FirestoreValue {
  if (value === null) return { nullValue: null };
  switch (typeof value) {
    case 'string':
      return { stringValue: value };
    case 'boolean':
      return { booleanValue: value };
    case 'number':
      if (!Number.isFinite(value)) throw new EnvelopeError(`invalid ${field}`, 400);
      // Firestore integers are int64, but a JSON number past 2^53-1 has
      // already lost precision in transit — storing it would write a
      // silently wrong odometer/counter. Fail closed instead.
      if (!Number.isSafeInteger(value) && Number.isInteger(value)) {
        throw new EnvelopeError(`invalid ${field}`, 400);
      }
      return Number.isInteger(value)
        ? { integerValue: String(value) }
        : { doubleValue: value };
    case 'object': {
      if (depth > MAX_VALUE_DEPTH) throw new EnvelopeError(`invalid ${field}`, 400);
      if (Array.isArray(value)) {
        return {
          arrayValue: {
            values: value.map((e) => encodeValue(e, field, depth + 1)),
          },
        };
      }
      const fields: Record<string, FirestoreValue> = {};
      for (const [k, v] of Object.entries(value as Record<string, unknown>)) {
        fields[k] = encodeValue(v, `${field}.${k}`, depth + 1);
      }
      return { mapValue: { fields } };
    }
    default:
      throw new EnvelopeError(`invalid ${field}`, 400);
  }
}

export function fieldsObject(fields: Map<string, FirestoreValue>): Record<string, FirestoreValue> {
  return Object.fromEntries(fields);
}

/// Server-side operation fingerprint for idempotency verification.
///
/// Canonical (key-sorted) JSON over the full logical operation identity —
/// type, entity, operation, authoritative document path, and coerced
/// Firestore fields. Computed on first write, stored on the idempotency
/// record, and recomputed on every replay: an identical retry matches and
/// is a verified duplicate, while the same key carrying a different
/// operation or payload is a conflict, never a silent old-result echo.
/// Deterministic and dependency-free; the client never sends this value.
export function envelopeFingerprint(env: ValidEnvelope): string {
  return stableStringify({
    entityType: env.entityType,
    entityId: env.entityId,
    operation: env.operation,
    docPath: env.docPath,
    fields: fieldsObject(env.firestoreFields),
  });
}

/// Canonical JSON with recursively sorted object keys. Only the plain
/// JSON shapes the encoder emits reach here (strings, integer/double
/// wrappers, booleans, timestamps, nulls, arrays, nested maps).
export function stableStringify(value: unknown): string {
  if (value === null || value === undefined) return 'null';
  switch (typeof value) {
    case 'string':
      return JSON.stringify(value);
    case 'boolean':
      return value ? 'true' : 'false';
    case 'number':
      return JSON.stringify(value);
    case 'object': {
      if (Array.isArray(value)) {
        return `[${value.map(stableStringify).join(',')}]`;
      }
      const keys = Object.keys(value as Record<string, unknown>).sort();
      const parts = keys.map(
        (k) =>
          `${JSON.stringify(k)}:${stableStringify((value as Record<string, unknown>)[k])}`,
      );
      return `{${parts.join(',')}}`;
    }
    default:
      return JSON.stringify(String(value));
  }
}

// Shared builders for the contract suite. Payload shapes mirror
// SyncQueueProcessor._buildPayload exactly (post-_jsonSafe: DateTimes
// are ISO strings on the wire).

export const UID = 'uid-1';
export const PROJECT_ID = 'mainstnd-dev';

export function fillUpPayload() {
  return {
    timestamp: '2026-09-01T08:00:00.000Z',
    litres: 10.5,
    odometerKm: 5000,
    isFullTank: true,
    odometerWasReset: false,
    costInr: 1050,
    wasManuallyCorrected: false,
  };
}

export function servicePayload() {
  return {
    serviceType: 'Oil change',
    odometerKm: 5200,
    serviceDate: '2026-09-02',
  };
}

export function documentPayload() {
  return {
    docType: 'insurance',
    docNumber: 'ABC-123',
    issueDate: '2026-01-01',
    expiryDate: '2027-01-01',
  };
}

export function metricsPayload() {
  return { fillUpsLogged: 3, servicesLogged: 1 };
}

export function envelope(
  entityType: string,
  overrides: Record<string, unknown> = {},
) {
  const parents: Record<string, string> = {
    fill_up: `users/${UID}/bikes/bike-1`,
    service_record: `users/${UID}/bikes/bike-1`,
    document: `users/${UID}/bikes/bike-1`,
    rider_metrics: `users/${UID}`,
  };
  const payloads: Record<string, Record<string, unknown>> = {
    fill_up: fillUpPayload(),
    service_record: servicePayload(),
    document: documentPayload(),
    rider_metrics: metricsPayload(),
  };
  return {
    entityType,
    entityId: `${entityType}-1`,
    parentPath: parents[entityType],
    operation: 'create',
    payload: payloads[entityType],
    idempotencyKey: `key-${entityType}-1`,
    ...overrides,
  };
}

export function postRequest(
  body: unknown,
  token = 'valid-token',
): Request {
  return new Request('https://worker.test/sync/write', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${token}`,
    },
    body: typeof body === 'string' ? body : JSON.stringify(body),
  });
}

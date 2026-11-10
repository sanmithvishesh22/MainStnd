import { beforeAll, afterAll, beforeEach, describe, expect, it } from 'vitest';
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  doc,
  getDoc,
  setDoc,
  updateDoc,
  deleteDoc,
  collection,
  getDocs,
  query,
} from 'firebase/firestore';
import fs from 'node:fs';

const projectId = 'mainstnd-dev';

let testEnv;

const OWNER_UID = 'test-owner';
const OTHER_UID = 'other-user';

const bikePath = `/users/${OWNER_UID}/bikes/test-bike`;
const ridePath = `${bikePath}/rides/test-ride`;
const fillUpPath = `${bikePath}/fillUps/test-fillup`;
const servicePath = `${bikePath}/serviceRecords/test-service`;

const validBike = {
  vehicleId: 'test_vehicle',
  purchaseDate: new Date('2026-08-01T00:00:00Z'),
  currentOdometer: 1000,
  initialOdometer: 1000,
  registrationNumber: null,
  photoUrl: null,
  createdAt: new Date('2026-08-01T00:00:00Z'),
  // T-304 Slice 4: new bikes are always active (D6).
  status: 'active',
};

const validRide = {
  startTime: new Date('2026-08-15T10:00:00Z'),
  endTime: new Date('2026-08-15T11:00:00Z'),
  distanceKm: 50,
};

const validFillUp = {
  timestamp: new Date('2026-08-15T12:00:00Z'),
  litres: 5.5,
  odometerKm: 1050,
  costInr: 600,
};

const validServiceRecord = {
  serviceType: 'paid_service',
  date: new Date('2026-08-15T13:00:00Z'),
  odometerKm: 1000,
  costInr: 1500,
};

beforeAll(async () => {
  testEnv = await initializeTestEnvironment({
    projectId,
    firestore: {
      host: '127.0.0.1',
      port: 8080,
      rules: fs.readFileSync('firestore.rules', 'utf8'),
    },
  });
});

afterAll(async () => {
  await testEnv.cleanup();
});

beforeEach(async () => {
  await testEnv.clearFirestore();

  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();

    await setDoc(doc(db, bikePath), validBike);

    await setDoc(doc(db, '/vehicles/test_vehicle'), {
      brand: 'Test',
      model: 'Test Vehicle',
      variant: 'Standard',
      category: 'motorcycle',
      engineDisplacement: 100,
      fuelType: 'petrol',
      emissionStandard: 'BS6',
      buildType: 'LOCAL',
      generation: 'Test Generation',
      productionFrom: 2026,
      productionTo: 2026,
      market: 'India',
      status: 'current',
      verificationStatus: 'verified',
    });

    await setDoc(doc(db, '/serviceIntervalRules/test_vehicle'), {
      serviceSchedule: [],
      source: {
        sourceUrl: 'https://example.com',
        sourceTitle: 'Test Service Manual',
        sourceType: 'owner_manual',
        sourceVersion: 'Test',
        sourceDate: new Date('2026-08-15T00:00:00Z'),
        sourcePages: [1],
      },
      lastVerified: new Date('2026-08-15T00:00:00Z'),
    });

    await setDoc(doc(db, '/warrantyRules/test'), {
      brand: 'Test',
      warrantyPeriodMonths: 24,
      warrantyPeriodKm: 30000,
      paidServiceWindowDays: 120,
      disclaimerNote: 'Test disclaimer',
      conditions: [],
      source: {
        sourceUrl: 'https://example.com',
        sourceTitle: 'Test Warranty Document',
        sourceType: 'official_warranty_document',
        sourceVersion: 'Test',
        sourceDate: new Date('2026-08-15T00:00:00Z'),
        sourcePages: [1],
      },
      lastVerified: new Date('2026-08-15T00:00:00Z'),
    });
  });
});

function dbFor(uid) {
  return testEnv.authenticatedContext(uid).firestore();
}

function anonymousDb() {
  return testEnv.unauthenticatedContext().firestore();
}

describe('User ownership', () => {
  it('allows owner to read their own bike', async () => {
    const db = dbFor(OWNER_UID);

    await assertSucceeds(
      getDoc(doc(db, bikePath)),
    );
  });

  it('denies another user access to the bike', async () => {
    const db = dbFor(OTHER_UID);

    await assertFails(
      getDoc(doc(db, bikePath)),
    );
  });

  it('denies unauthenticated access to the bike', async () => {
    const db = anonymousDb();

    await assertFails(
      getDoc(doc(db, bikePath)),
    );
  });
});

describe('Bike validation', () => {
  it('allows valid bike creation', async () => {
    const db = dbFor(OWNER_UID);

    await assertSucceeds(
      setDoc(
        doc(db, `/users/${OWNER_UID}/bikes/new-bike`),
        validBike,
      ),
    );
  });

  it('denies bike creation without vehicleId', async () => {
    const db = dbFor(OWNER_UID);

    const data = { ...validBike };
    delete data.vehicleId;

    await assertFails(
      setDoc(
        doc(db, `/users/${OWNER_UID}/bikes/no-vehicle-id`),
        data,
      ),
    );
  });

  it('denies bike creation with empty vehicleId', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(
        doc(db, `/users/${OWNER_UID}/bikes/empty-vehicle-id`),
        {
          ...validBike,
          vehicleId: '',
        },
      ),
    );
  });

  it('denies bike creation with duplicated brand/model/variant fields', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(
        doc(db, `/users/${OWNER_UID}/bikes/duplicated-fields`),
        {
          ...validBike,
          brand: 'KTM',
          model: '390 Duke',
          variant: 'Standard',
        },
      ),
    );
  });

  it('denies negative odometer on bike creation', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(
        doc(db, `/users/${OWNER_UID}/bikes/negative-odo`),
        {
          ...validBike,
          currentOdometer: -1,
        },
      ),
    );
  });

  it('allows odometer increase', async () => {
    const db = dbFor(OWNER_UID);

    await assertSucceeds(
      updateDoc(
        doc(db, bikePath),
        {
          currentOdometer: 1200,
        },
      ),
    );
  });

  it('denies odometer rollback', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      updateDoc(
        doc(db, bikePath),
        {
          currentOdometer: 900,
        },
      ),
    );
  });

  it('denies changing vehicleId after creation', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      updateDoc(
        doc(db, bikePath),
        {
          vehicleId: 'different_vehicle',
        },
      ),
    );
  });

  it('denies bike creation without initialOdometer', async () => {
    const db = dbFor(OWNER_UID);

    const data = { ...validBike };
    delete data.initialOdometer;

    await assertFails(
      setDoc(
        doc(db, `/users/${OWNER_UID}/bikes/no-initial-odo`),
        data,
      ),
    );
  });

  it('denies negative initialOdometer on bike creation', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(
        doc(db, `/users/${OWNER_UID}/bikes/negative-initial-odo`),
        {
          ...validBike,
          initialOdometer: -1,
        },
      ),
    );
  });

  it('denies changing initialOdometer after creation', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      updateDoc(
        doc(db, bikePath),
        {
          initialOdometer: 500,
        },
      ),
    );
  });

  it('legacy bike without initialOdometer still accepts odometer updates', async () => {
    // Bikes created before the field existed carry no value and must
    // not gain one here; they keep working with the legacy baseline.
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      const data = { ...validBike };
      delete data.initialOdometer;
      await setDoc(doc(db, `/users/${OWNER_UID}/bikes/legacy-bike`), data);
    });

    const db = dbFor(OWNER_UID);

    await assertSucceeds(
      updateDoc(
        doc(db, `/users/${OWNER_UID}/bikes/legacy-bike`),
        {
          currentOdometer: 1200,
        },
      ),
    );
  });

  it('denies backfilling initialOdometer onto a legacy bike', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      const data = { ...validBike };
      delete data.initialOdometer;
      await setDoc(doc(db, `/users/${OWNER_UID}/bikes/legacy-bike-2`), data);
    });

    const db = dbFor(OWNER_UID);

    await assertFails(
      updateDoc(
        doc(db, `/users/${OWNER_UID}/bikes/legacy-bike-2`),
        {
          initialOdometer: 1000,
        },
      ),
    );
  });
});

describe('Bike status lifecycle (T-304 D6/D10)', () => {
  it('accepts marking a bike sold', async () => {
    const db = dbFor(OWNER_UID);

    await assertSucceeds(
      updateDoc(
        doc(db, bikePath),
        {
          status: 'sold',
        },
      ),
    );
  });

  it('rejects an invalid status value on update', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      updateDoc(
        doc(db, bikePath),
        {
          status: 'archived',
        },
      ),
    );
  });

  it('denies bike creation with status sold', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(
        doc(db, `/users/${OWNER_UID}/bikes/pre-sold`),
        {
          ...validBike,
          status: 'sold',
        },
      ),
    );
  });

  it('denies bike creation with an invalid status', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(
        doc(db, `/users/${OWNER_UID}/bikes/bad-status`),
        {
          ...validBike,
          status: 'archived',
        },
      ),
    );
  });

  it('denies bike creation without status', async () => {
    const db = dbFor(OWNER_UID);

    const data = { ...validBike };
    delete data.status;

    await assertFails(
      setDoc(
        doc(db, `/users/${OWNER_UID}/bikes/no-status`),
        data,
      ),
    );
  });

  it('denies another user from marking the bike sold', async () => {
    const db = dbFor(OTHER_UID);

    await assertFails(
      updateDoc(
        doc(db, bikePath),
        {
          status: 'sold',
        },
      ),
    );
  });
});

describe('Ride validation', () => {
  it('allows a valid ride', async () => {
    const db = dbFor(OWNER_UID);

    await assertSucceeds(
      setDoc(doc(db, ridePath), validRide),
    );
  });

  it('denies negative distance', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, `${bikePath}/rides/negative-distance`), {
        ...validRide,
        distanceKm: -1,
      }),
    );
  });

  it('denies endTime before startTime', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, `${bikePath}/rides/bad-time`), {
        ...validRide,
        startTime: new Date('2026-08-15T11:00:00Z'),
        endTime: new Date('2026-08-15T10:00:00Z'),
      }),
    );
  });
});

describe('Fill-up validation', () => {
  // T-301 cutover: FillUp writes go through the backend Worker. Direct
  // client create/update is denied; field-level validation below is
  // retained (still failing, now at the deny-all gate) and reads stay open.
  it('denies direct client fill-up create (backend-only write path)',
      async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, fillUpPath), validFillUp),
    );
  });

  it('denies direct client fill-up update (backend-only write path)',
      async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), fillUpPath), validFillUp);
    });
    const db = dbFor(OWNER_UID);

    await assertFails(
      updateDoc(doc(db, fillUpPath), { litres: 9.5 }),
    );
  });

  it('allows owner fill-up read (pull path unaffected)', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), fillUpPath), validFillUp);
    });
    const db = dbFor(OWNER_UID);

    await assertSucceeds(
      getDoc(doc(db, fillUpPath)),
    );
  });

  it('denies zero litres', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, `${bikePath}/fillUps/zero-litres`), {
        ...validFillUp,
        litres: 0,
      }),
    );
  });

  it('denies negative litres', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, `${bikePath}/fillUps/negative-litres`), {
        ...validFillUp,
        litres: -2,
      }),
    );
  });

  it('denies negative fill-up odometer', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, `${bikePath}/fillUps/negative-odo`), {
        ...validFillUp,
        odometerKm: -1,
      }),
    );
  });

  it('denies negative fill-up cost', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, `${bikePath}/fillUps/negative-cost`), {
        ...validFillUp,
        costInr: -1,
      }),
    );
  });

  it('denies null fill-up cost on direct write (backend-only path)',
      async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, `${bikePath}/fillUps/null-cost`), {
        ...validFillUp,
        costInr: null,
      }),
    );
  });
});

describe('Service record validation', () => {
  it('allows a valid service record', async () => {
    const db = dbFor(OWNER_UID);

    await assertSucceeds(
      setDoc(doc(db, servicePath), validServiceRecord),
    );
  });

  it('denies empty serviceType', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, `${bikePath}/serviceRecords/empty-type`), {
        ...validServiceRecord,
        serviceType: '',
      }),
    );
  });

  it('denies negative service odometer', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, `${bikePath}/serviceRecords/negative-odo`), {
        ...validServiceRecord,
        odometerKm: -1,
      }),
    );
  });

  it('denies negative service cost', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, `${bikePath}/serviceRecords/negative-cost`), {
        ...validServiceRecord,
        costInr: -1,
      }),
    );
  });
});

describe('Documents (T-311)', () => {
  const documentPath = `${bikePath}/documents/test-doc`;

  const validDocument = {
    docType: 'puc',
    docNumber: 'PUC 12-AB 3456',
    issueDate: new Date('2026-01-10T00:00:00Z'),
    expiryDate: new Date('2026-07-10T00:00:00Z'),
  };

  it('allows owner read of documents', async () => {
    const db = dbFor(OWNER_UID);

    await assertSucceeds(
      getDoc(doc(db, documentPath)),
    );
  });

  it('denies other-user read of documents', async () => {
    const db = dbFor(OTHER_UID);

    await assertFails(
      getDoc(doc(db, documentPath)),
    );
  });

  it('denies direct client create (backend Worker only)', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, documentPath), validDocument),
    );
  });

  it('denies direct client update (backend Worker only)', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      updateDoc(doc(db, documentPath), validDocument),
    );
  });

  it('allows owner delete of a seeded document', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();

      await setDoc(doc(db, documentPath), validDocument);
    });
    const db = dbFor(OWNER_UID);

    await assertSucceeds(
      deleteDoc(doc(db, documentPath)),
    );
  });

  it('denies other-user delete of a seeded document', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();

      await setDoc(doc(db, documentPath), validDocument);
    });
    const db = dbFor(OTHER_UID);

    await assertFails(
      deleteDoc(doc(db, documentPath)),
    );
  });
});

describe('Server-authoritative collections', () => {
  it('allows authenticated read of vehicles', async () => {
    const db = dbFor(OWNER_UID);

    await assertSucceeds(
      getDoc(doc(db, '/vehicles/test_vehicle')),
    );
  });

  it('denies unauthenticated read of vehicles', async () => {
    const db = anonymousDb();

    await assertFails(
      getDoc(doc(db, '/vehicles/test_vehicle')),
    );
  });

  it('denies client write to vehicles', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, '/vehicles/client-write'), {
        brand: 'Fake',
      }),
    );
  });

  it('allows authenticated read of service rules', async () => {
    const db = dbFor(OWNER_UID);

    await assertSucceeds(
      getDoc(doc(db, '/serviceIntervalRules/test_vehicle')),
    );
  });

  it('denies unauthenticated read of service rules', async () => {
    const db = anonymousDb();

    await assertFails(
      getDoc(doc(db, '/serviceIntervalRules/test_vehicle')),
    );
  });

  it('denies client write to service rules', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, '/serviceIntervalRules/client-write'), {
        serviceSchedule: [],
      }),
    );
  });

  it('allows authenticated read of warranty rules', async () => {
    const db = dbFor(OWNER_UID);

    await assertSucceeds(
      getDoc(doc(db, '/warrantyRules/test')),
    );
  });

  it('denies unauthenticated read of warranty rules', async () => {
    const db = anonymousDb();

    await assertFails(
      getDoc(doc(db, '/warrantyRules/test')),
    );
  });

  it('denies client write to warranty rules', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, '/warrantyRules/client-write'), {
        brand: 'Fake',
      }),
    );
  });
});

describe('Add Bike D18 field set', () => {
  // D18: Add Bike writes vehicleId + currentOdometer + initialOdometer
  // (creation baseline, equal to the entered reading) +
  // registrationNumber + createdAt. purchaseDate and photoUrl are NOT
  // collected. T-304 Slice 4 adds status: 'active' (D6). The rules use
  // hasOnly() so this subset must be accepted.

  const d18Bike = {
    vehicleId: 'test_vehicle',
    currentOdometer: 0,
    initialOdometer: 0,
    registrationNumber: 'KA02LN1123',
    createdAt: new Date('2026-09-07T00:00:00Z'),
    status: 'active',
  };

  it('accepts the D18 shape on create', async () => {
    const db = dbFor(OWNER_UID);

    await assertSucceeds(
      setDoc(
        doc(db, `/users/${OWNER_UID}/bikes/d18-bike`),
        d18Bike,
      ),
    );
  });

  it('accepts D18 shape with zero odometer', async () => {
    const db = dbFor(OWNER_UID);

    await assertSucceeds(
      setDoc(
        doc(db, `/users/${OWNER_UID}/bikes/d18-zero-odo`),
        { ...d18Bike, currentOdometer: 0 },
      ),
    );
  });

  it('rejects an extra field not in the hasOnly list', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(
        doc(db, `/users/${OWNER_UID}/bikes/d18-extra`),
        { ...d18Bike, nickname: 'My Ride' },
      ),
    );
  });

  it('accepts D18 shape with null registrationNumber', async () => {
    // The model permits null for backward compatibility; the UI enforces
    // non-empty. The rules must not reject null.
    const db = dbFor(OWNER_UID);

    await assertSucceeds(
      setDoc(
        doc(db, `/users/${OWNER_UID}/bikes/d18-null-reg`),
        { ...d18Bike, registrationNumber: null },
      ),
    );
  });

  it('rejects D18 shape with negative odometer', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(
        doc(db, `/users/${OWNER_UID}/bikes/d18-neg-odo`),
        { ...d18Bike, currentOdometer: -1 },
      ),
    );
  });

  it('rejects D18 shape without vehicleId', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(
        doc(db, `/users/${OWNER_UID}/bikes/d18-no-vid`),
        {
          currentOdometer: 0,
          registrationNumber: 'KA02LN1123',
          createdAt: new Date('2026-09-07T00:00:00Z'),
        },
      ),
    );
  });

  it('rejects D18 shape with empty vehicleId', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(
        doc(db, `/users/${OWNER_UID}/bikes/d18-empty-vid`),
        { ...d18Bike, vehicleId: '' },
      ),
    );
  });
});

describe('User profile defaultBikeId', () => {
  it('allows owner to update defaultBikeId on their profile', async () => {
    const db = dbFor(OWNER_UID);

    // Create the user profile first.
    await setDoc(doc(db, `/users/${OWNER_UID}`), {
      displayName: 'Test User',
      phoneNumber: null,
      email: 'test@example.com',
      createdAt: new Date('2026-09-07T00:00:00Z'),
      defaultBikeId: null,
    });

    await assertSucceeds(
      updateDoc(doc(db, `/users/${OWNER_UID}`), {
        defaultBikeId: 'some-bike-id',
      }),
    );
  });

  it('denies another user from updating the profile', async () => {
    // Seed the profile via admin.
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, `/users/${OWNER_UID}`), {
        displayName: 'Test User',
        phoneNumber: null,
        email: 'test@example.com',
        createdAt: new Date('2026-09-07T00:00:00Z'),
        defaultBikeId: null,
      });
    });

    const db = dbFor(OTHER_UID);

    await assertFails(
      updateDoc(doc(db, `/users/${OWNER_UID}`), {
        defaultBikeId: 'hijacked-bike-id',
      }),
    );
  });
});

describe('Removed / unknown collections', () => {
  it('denies client access to costBenchmarks', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      getDoc(doc(db, '/costBenchmarks/commuter')),
    );
  });

  it('denies access to unknown collections', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      getDoc(doc(db, '/randomCollection/test')),
    );
  });
});

describe('Delete behavior', () => {
  // T-304 D9/D10: physical bike deletion is denied for everyone, because
  // the rules cannot prove a bike has no historical records and no
  // application flow deletes a bike. Selling is the lifecycle operation.
  it('denies the owner physical deletion of their bike', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      deleteDoc(doc(db, bikePath)),
    );
  });

  it('denies another user from deleting the bike', async () => {
    const db = dbFor(OTHER_UID);

    await assertFails(
      deleteDoc(doc(db, bikePath)),
    );
  });
});

describe('Rider metrics validation', () => {
  // T-204 / T-207: one metrics document per rider at
  // users/{uid}/riderMetrics/{uid}, written on the ordinary sync queue.
  // Owner isolation comes from isOwner(userId); there is deliberately no
  // metricId == uid invariant (D-T204-2). Validation: fillUpsLogged is a
  // number >= 0 and updatedAt is a timestamp.
  const metricsPath = `/users/${OWNER_UID}/riderMetrics/${OWNER_UID}`;

  const validMetrics = {
    fillUpsLogged: 3,
    updatedAt: new Date('2026-09-10T00:00:00Z'),
  };

  // Seed the metrics document via admin so read/update/delete tests have a
  // pre-existing doc, mirroring the profile tests' withSecurityRulesDisabled.
  async function seedMetrics() {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), metricsPath), validMetrics);
    });
  }

  it('denies direct client metrics create (backend-only write path)',
      async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, metricsPath), validMetrics),
    );
  });

  it('denies direct client metrics update (backend-only write path)',
      async () => {
    await seedMetrics();

    const db = dbFor(OWNER_UID);

    await assertFails(
      updateDoc(doc(db, metricsPath), {
        fillUpsLogged: 4,
        updatedAt: new Date('2026-09-11T00:00:00Z'),
      }),
    );
  });

  it('allows the owner to read their metrics document', async () => {
    await seedMetrics();

    const db = dbFor(OWNER_UID);

    await assertSucceeds(
      getDoc(doc(db, metricsPath)),
    );
  });

  it('allows the owner to delete their metrics document', async () => {
    await seedMetrics();

    const db = dbFor(OWNER_UID);

    await assertSucceeds(
      deleteDoc(doc(db, metricsPath)),
    );
  });

  it('denies another rider reading the owner metrics document', async () => {
    await seedMetrics();

    const db = dbFor(OTHER_UID);

    await assertFails(
      getDoc(doc(db, metricsPath)),
    );
  });

  it('denies another rider writing under the owner path', async () => {
    const db = dbFor(OTHER_UID);

    await assertFails(
      setDoc(doc(db, metricsPath), validMetrics),
    );
  });

  it('denies unauthenticated access to the metrics document', async () => {
    await seedMetrics();

    const db = anonymousDb();

    await assertFails(
      getDoc(doc(db, metricsPath)),
    );
  });

  it('denies negative fillUpsLogged', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, metricsPath), {
        ...validMetrics,
        fillUpsLogged: -1,
      }),
    );
  });

  it('denies wrong-type fillUpsLogged', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, metricsPath), {
        ...validMetrics,
        fillUpsLogged: 'three',
      }),
    );
  });

  it('denies wrong-type updatedAt', async () => {
    const db = dbFor(OWNER_UID);

    await assertFails(
      setDoc(doc(db, metricsPath), {
        ...validMetrics,
        updatedAt: 'yesterday',
      }),
    );
  });
});

describe('T-205 owned-zone regression', () => {
  // D-T205-1: broad owned-record-zone regression coverage. The five cases —
  // cross-rider read, cross-rider write, unauthenticated, malformed write,
  // broad query — are already covered above EXCEPT (a) cross-rider write to the
  // bike subcollections and (b) the unconstrained-query pair. These close both.
  //
  // D-T205-2: a rider's query over their OWN ownership path must succeed, and a
  // broad/unconstrained query that reaches ACROSS the ownership boundary must be
  // rejected whole — Firestore rules do not trim query results, they refuse the
  // query. The model is path ownership; firestore.rules is unchanged and no
  // collectionGroup rules are added.

  // --- Cross-rider write across the owned subcollections ---
  // validBike / validFillUp are otherwise valid, so the denial is ownership
  // (isOwner(userId) with userId = OWNER, requester = OTHER), not shape.
  it('denies another rider creating a bike under the owner path', async () => {
    const db = dbFor(OTHER_UID);

    await assertFails(
      setDoc(doc(db, `/users/${OWNER_UID}/bikes/hijacked-bike`), validBike),
    );
  });

  it('denies another rider creating a fill-up under the owner path', async () => {
    const db = dbFor(OTHER_UID);

    await assertFails(
      setDoc(doc(db, `${bikePath}/fillUps/hijacked-fillup`), validFillUp),
    );
  });

  // --- Unconstrained / broad query (D-T205-2) ---
  it('allows a rider an unconstrained query over their own collection path', async () => {
    // beforeEach seeds a bike under the owner, so this list query must run and
    // return it — non-vacuous proof the own-path query is permitted.
    const db = dbFor(OWNER_UID);

    const snap = await assertSucceeds(
      getDocs(query(collection(db, `/users/${OWNER_UID}/bikes`))),
    );
    expect(snap.empty).toBe(false);
  });

  it('denies a broad cross-rider query over another rider collection path', async () => {
    // Seed a document under the OTHER rider so the target collection is
    // non-empty: this proves the rules REFUSE the whole query, rather than the
    // query merely returning an empty result set.
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(
        doc(context.firestore(), `/users/${OTHER_UID}/bikes/other-bike`),
        validBike,
      );
    });

    const db = dbFor(OWNER_UID);

    await assertFails(
      getDocs(query(collection(db, `/users/${OTHER_UID}/bikes`))),
    );
  });
});

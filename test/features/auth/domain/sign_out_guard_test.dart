// T-110 Phase 1 half -- the refusal.
//
// No mocks and no database: the guard's whole contract is "ask, then either
// call signOut or don't", so the two collaborators are recorded closures. That
// is also what proves the negative the ticket actually cares about -- on a
// refusal, signOut is never invoked at all, which is stronger than asserting
// the session survived it.

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/auth/domain/sign_out_guard.dart';
import 'package:mainstnd/features/maintenance/data/unresolved_capture_repository.dart';

void main() {
  test('an unresolved capture refuses, and sign-out is never called', () async {
    int signOutCalls = 0;
    final guard = SignOutGuard(
      hasUnresolvedCapture: () async => true,
      signOut: () async => signOutCalls++,
    );

    expect(await guard(), SignOutOutcome.refusedUnresolvedCapture);
    // Still authenticated, because the one call that could end the session
    // did not happen.
    expect(signOutCalls, 0);
  });

  test('no unresolved capture signs out exactly once', () async {
    int signOutCalls = 0;
    final guard = SignOutGuard(
      hasUnresolvedCapture: () async => false,
      signOut: () async => signOutCalls++,
    );

    expect(await guard(), SignOutOutcome.signedOut);
    expect(signOutCalls, 1);
  });

  test('the predicate is asked before sign-out, not after', () async {
    final List<String> order = <String>[];
    final guard = SignOutGuard(
      hasUnresolvedCapture: () async {
        order.add('checked');
        return false;
      },
      signOut: () async => order.add('signed out'),
    );

    await guard();
    expect(order, <String>['checked', 'signed out']);
  });

  test('a failing sign-out propagates rather than reporting success', () async {
    final guard = SignOutGuard(
      hasUnresolvedCapture: () async => false,
      signOut: () async => throw StateError('network gone'),
    );

    // Never destroy local data in response to an error: the caller must see
    // the failure, not a signedOut it can act on.
    await expectLater(guard(), throwsStateError);
  });

  test('there is exactly one refusal message and it is not empty', () {
    expect(SignOutGuard.refusalMessage, isNotEmpty);
  });

  // The wiring `main.dart` performs, against a real database rather than a
  // closure: the guard's predicate IS the repository's, and reference data is
  // untouched either way. Only the sign-out action stays a closure, because
  // calling the real one needs Firebase.
  group('wired to the real capture repository', () {
    late AppDatabase db;
    late UnresolvedCaptureRepository captures;
    late int signOutCalls;
    late SignOutGuard guard;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      captures = UnresolvedCaptureRepository(db);
      signOutCalls = 0;
      guard = SignOutGuard(
        hasUnresolvedCapture: captures.hasUnresolved,
        signOut: () async => signOutCalls++,
      );
    });

    tearDown(() => db.close());

    Future<void> seedReferenceData() async {
      await db.into(db.vehicles).insert(
        VehiclesCompanion.insert(
          vehicleId: 'ktm_390_duke_399',
          brand: 'KTM',
          model: '390 Duke',
          variant: const Value('Standard'),
          category: 'motorcycle',
          engineDisplacement: 398.63,
          fuelType: 'petrol',
          emissionStandard: 'BS6_PHASE_2',
          buildType: 'CKD',
          generation: '399cc Generation',
          productionFrom: 2024,
          market: 'India',
          status: 'current',
          verificationStatus: 'needs_review',
          source: const <String, dynamic>{'sourceType': 'owner_manual'},
          lastVerified: '2026-08-16',
        ),
      );
      await db.into(db.serviceIntervalRules).insert(
        ServiceIntervalRulesCompanion.insert(
          vehicleId: 'ktm_390_duke_399',
          costTier: 'premium',
          serviceSchedule: const <dynamic>[],
          source: const <String, dynamic>{'sourceType': 'owner_manual'},
          lastVerified: '2026-08-16',
        ),
      );
    }

    test('a real unresolved capture refuses and survives the attempt', () async {
      final int id = await captures.create(
        brand: 'Ola',
        model: 'Roadster X',
        variant: 'Standard',
        selectedYear: 2026,
      );

      expect(await guard(), SignOutOutcome.refusedUnresolvedCapture);
      expect(signOutCalls, 0);

      // Not deleted, not mutated, not resolved.
      final UnresolvedBikeCaptureRow row = (await captures.find(id))!;
      expect(row.status, captureStatusUnresolved);
      expect(row.brand, 'Ola');
      expect(row.model, 'Roadster X');
      expect(row.vehicleId, isNull);
      expect(row.resolvedAt, isNull);
      expect(await captures.all(), hasLength(1));
    });

    test('an empty capture table signs out', () async {
      expect(await guard(), SignOutOutcome.signedOut);
      expect(signOutCalls, 1);
    });

    test('reference data survives a successful sign-out', () async {
      await seedReferenceData();

      expect(await guard(), SignOutOutcome.signedOut);

      expect(await db.select(db.vehicles).get(), hasLength(1));
      expect(await db.select(db.serviceIntervalRules).get(), hasLength(1));
    });

    test('reference data survives a refused sign-out', () async {
      await seedReferenceData();
      await captures.create(
        brand: 'Ola',
        model: 'Roadster X',
        variant: 'Standard',
        selectedYear: 2026,
      );

      expect(await guard(), SignOutOutcome.refusedUnresolvedCapture);

      expect(await db.select(db.vehicles).get(), hasLength(1));
      expect(await db.select(db.serviceIntervalRules).get(), hasLength(1));
    });
  });
}

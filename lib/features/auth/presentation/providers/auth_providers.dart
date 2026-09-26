import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/sync/backend_sync_writer.dart';
import '../../data/auth_repository.dart';
import '../../data/user_profile_repository.dart';
import '../../domain/auth_user.dart';

/// Single shared instance — created once, reused everywhere it's read.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository();
});

/// Reactive auth state. UI (your teammate's side) watches this to
/// decide whether to show signed-in or signed-out screens, and reacts
/// automatically when that changes — no manual polling or refresh.
final authStateChangesProvider = StreamProvider<AuthUser?>((ref) {
  final repo = ref.watch(authRepositoryProvider);
  return repo.authStateChanges;
});

/// Convenience accessor for the current user without unwrapping the
/// AsyncValue every time.
///
/// Returns null both while auth state is still loading AND when
/// genuinely signed out — if UI needs to tell those two apart (e.g.
/// to show a splash/loading screen vs. a real login screen), watch
/// authStateChangesProvider directly instead and check
/// `.isLoading`/`.hasValue`.
final currentUserProvider = Provider<AuthUser?>((ref) {
  return ref.watch(authStateChangesProvider).valueOrNull;
});

final userProfileRepositoryProvider = Provider<UserProfileRepository>((ref) {
  return UserProfileRepository();
});

/// Ensures a `/users/{uid}` Firestore profile exists for the current
/// user, automatically, whenever auth state changes to a signed-in
/// user — no call site elsewhere in the app needs to remember to
/// trigger this manually.
///
/// Riverpod re-runs this FutureProvider whenever the value it watches
/// (authStateChangesProvider) changes — including the transition from
/// signed-out to signed-in, which is exactly the moment a new profile
/// might need creating. It's a fast no-op (single read) if the
/// profile already exists.
///
/// UI can optionally watch this at the app root to gate first-frame
/// rendering until profile creation is confirmed, but doesn't have
/// to — this runs regardless of whether anything watches it, as long
/// as it's read at least once (e.g. from the app root widget).
final userProfileBootstrapProvider = FutureProvider<void>((ref) async {
  final user = ref.watch(authStateChangesProvider).valueOrNull;
  if (user == null) return;

  final repo = ref.watch(userProfileRepositoryProvider);
  await repo.ensureUserProfileExists(user);
});

/// Streams the current user's defaultBikeId. The composition root watches this
/// to decide which bike is labelled "Default" in the list.
///
/// autoDispose: this owns an auth-gated Firestore listener (`users/{uid}`
/// document), so its lifetime must end with the signed-in session.
/// Otherwise the subscription survives sign-out, the backend re-evaluates
/// it with null auth (PERMISSION_DENIED), and the latched error poisons
/// the next sign-in with the same uid instead of a fresh listener.
final defaultBikeIdStreamProvider = StreamProvider.autoDispose
    .family<String?, String>((ref, uid) {
      final repo = ref.watch(userProfileRepositoryProvider);
      return repo.watchDefaultBikeId(uid);
    });

/// Streams the rider-chosen MainStnd username, if set. The composition
/// root watches this to decide between the username-setup screen
/// (first-time user) and the dashboard (returning user with a username).
///
/// autoDispose, same reason as [defaultBikeIdStreamProvider]: auth-gated
/// Firestore listener, must not outlive the signed-in session.
final usernameProvider = StreamProvider.autoDispose.family<String?, String>((
  ref,
  uid,
) {
  final repo = ref.watch(userProfileRepositoryProvider);
  return repo.watchUsername(uid);
});

/// Fresh server-side email-verified flag for one uid, read via an
/// explicit reload (authStateChanges does not re-emit after the rider
/// verifies through Firebase's link flow). Watched by _AuthGate only for
/// email/password users; the verify screen invalidates it after a
/// successful check so the gate re-evaluates and routes onward.
/// autoDispose: bound to the gate's watch lifetime like the other
/// auth-gated reads.
final emailVerifiedProvider =
    FutureProvider.autoDispose.family<bool, String>((ref, uid) async {
      final repo = ref.watch(authRepositoryProvider);
      return repo.refreshEmailVerified();
    });

/// T-301 backend write transport (D301-B1/B2).
///
/// Lives here — not in fuel providers — because only the auth feature may
/// read the ID token, and features never import each other (Rules.md §8;
/// features → core is allowed). The tear-off matches [TokenProvider]
/// exactly. Endpoint is the cutover placeholder until deployment.
final backendSyncWriterProvider = Provider<BackendSyncWriter>((ref) {
  return BackendSyncWriter(
    config: BackendConfig(endpoint: Uri.parse(t301SyncEndpoint)),
    tokenProvider: ref.watch(authRepositoryProvider).getIdToken,
  );
});

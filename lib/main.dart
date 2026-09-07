import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'firebase_options.dart';
import 'core/firebase/firestore_config.dart';
import 'core/sync/reference_data_hydrator.dart';
import 'features/auth/domain/sign_out_guard.dart';
import 'features/auth/presentation/providers/auth_providers.dart';
import 'features/maintenance/presentation/providers/maintenance_providers.dart';
import 'features/maintenance/presentation/screens/maintenance_debug_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  // Before anything reads or writes Firestore. See the function's own doc
  // comment for why the cache is off (T-102 criterion 3).
  configureFirestore();
  final container = ProviderContainer();
  await container.read(authRepositoryProvider).initialize();
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const MainStndApp(),
    ),
  );
}

class MainStndApp extends StatelessWidget {
  const MainStndApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MainStnd',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.deepOrange,
        useMaterial3: true,
      ),
      home: const _AuthGate(),
    );
  }
}

/// Temporary root screen — routes based on auth state until real
/// login/home screens exist (your teammate's UI work). Reading
/// userProfileBootstrapProvider here is what makes automatic
/// `/users/{uid}` creation actually happen on sign-in — see
/// mainstnd-auth-complete's README for why this has to be watched
/// somewhere near the app root.
class _AuthGate extends ConsumerWidget {
  const _AuthGate();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(userProfileBootstrapProvider);
    final authState = ref.watch(authStateChangesProvider);
    return authState.when(
      data: (user) {
        // Reference data is refreshed from here, not from main(): every one of
        // the three collections is gated on an authenticated request by
        // firestore.rules, so this must not fire before sign-in -- hence
        // inside the signed-in branch rather than at the top of build like
        // userProfileBootstrapProvider above, which tolerates running signed
        // out. core/sync cannot watch auth state for itself either, because
        // the pre-commit hook makes any core/ -> features/ import an error,
        // so the composition root does the wiring. It is a plain
        // FutureProvider, so it runs once per launch however often this
        // rebuilds.
        if (user != null) {
          ref.watch(referenceDataRefreshProvider);
        }
        return Scaffold(
          appBar: AppBar(title: const Text('MainStnd')),
          body: Center(
            child: user == null
                ? const _TempDebugSignInForm()
                : _SignedInHome(uid: user.uid),
          ),
        );
      },
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (err, stack) => Scaffold(
        body: Center(child: Text('Auth error: $err')),
      ),
    );
  }
}

/// Signed-in placeholder — was previously just a text summary with no
/// way to reach anything. Adds a single button to the maintenance
/// debug screen (TEMP-DEBUG, see maintenance_debug_screen.dart's doc
/// comment) so nextServiceReminderProvider can be checked against
/// real Firestore data. Delete the button once real navigation/home
/// UI exists.
///
/// This is also where the signed-in uid crosses from auth into
/// maintenance (T-111). The composition root is the one place allowed to
/// know both features, so maintenance takes the uid as an argument
/// instead of importing `auth_providers.dart` for it.
///
/// T-110's Phase 1 half is wired here for the same reason: the refusal needs a
/// fact from maintenance and an action from auth, and neither feature may
/// import the other. [SignOutGuard] takes both as functions and this file
/// supplies them. The button and the message are TEMP-DEBUG like everything
/// else on this screen — the real confirmation UI is the teammate's, and this
/// deliberately does not build one.
class _SignedInHome extends ConsumerStatefulWidget {
  const _SignedInHome({required this.uid});

  final String uid;

  @override
  ConsumerState<_SignedInHome> createState() => _SignedInHomeState();
}

class _SignedInHomeState extends ConsumerState<_SignedInHome> {
  String? _signOutRefusal;
  bool _signingOut = false;

  Future<void> _signOut() async {
    setState(() {
      _signingOut = true;
      _signOutRefusal = null;
    });
    try {
      final guard = SignOutGuard(
        hasUnresolvedCapture: ref
            .read(unresolvedCaptureRepositoryProvider)
            .hasUnresolved,
        signOut: ref.read(authRepositoryProvider).signOut,
      );
      final outcome = await guard();
      if (!mounted) return;
      // On signedOut there is nothing to do: authStateChangesProvider emits
      // null and _AuthGate rebuilds into the signed-out branch.
      if (outcome == SignOutOutcome.refusedUnresolvedCapture) {
        setState(() => _signOutRefusal = SignOutGuard.refusalMessage);
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Signed in as ${widget.uid}\n\n'
          'Check Firestore console — a /users/${widget.uid} profile should exist.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => MaintenanceDebugScreen(uid: widget.uid),
            ),
          ),
          child: const Text('[TEMP] Open Maintenance Debug'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _signingOut ? null : _signOut,
          child: const Text('Sign out'),
        ),
        if (_signOutRefusal != null)
          Padding(
            padding: const EdgeInsets.only(top: 12, left: 24, right: 24),
            child: Text(
              _signOutRefusal!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red),
            ),
          ),
      ],
    );
  }
}

/// TEMP-DEBUG — not real login UI. Delete once the teammate builds
/// the actual sign-in screen(s) (per mainstnd-auth-requirements.md:
/// Phone, Google, Email/Password). This wires email/password (sign-in,
/// sign-up, password reset) and Google sign-in, only to make it possible
/// to reach a signed-in state for testing without waiting on that UI work.
class _TempDebugSignInForm extends ConsumerStatefulWidget {
  const _TempDebugSignInForm();

  @override
  ConsumerState<_TempDebugSignInForm> createState() => _TempDebugSignInFormState();
}

class _TempDebugSignInFormState extends ConsumerState<_TempDebugSignInForm> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = ref.read(authRepositoryProvider);
      await repo.signInWithEmail(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      // No further action needed — authStateChangesProvider will pick
      // up the change and _AuthGate will rebuild automatically.
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signUp() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).signUpWithEmail(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Enter an email address first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).sendPasswordResetEmail(
        email: email,
      );
      if (mounted) setState(() => _error = 'Password reset email sent.');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref.read(authRepositoryProvider).signInWithGoogle();
      if (result == null && mounted) {
        setState(() => _error = 'Google sign-in cancelled.');
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Signed out — auth repository is wired and ready.\n\n'
            '[TEMP-DEBUG] sign in below to test against real data. '
            'Create a test user first in the Firebase console '
            '(Authentication tab \u2192 Add user).',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _emailController,
            decoration: const InputDecoration(labelText: 'Email'),
            keyboardType: TextInputType.emailAddress,
          ),
          TextField(
            controller: _passwordController,
            decoration: const InputDecoration(labelText: 'Password'),
            obscureText: true,
          ),
          const SizedBox(height: 16),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_error!, style: const TextStyle(color: Colors.red)),
            ),
          ElevatedButton(
            onPressed: _busy ? null : _signIn,
            child: _busy
                ? const SizedBox(
                    height: 16, width: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Sign in'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : _signUp,
            child: const Text('[TEMP] Create account'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _busy ? null : _resetPassword,
            child: const Text('[TEMP] Reset password'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _busy ? null : _signInWithGoogle,
            child: const Text('[TEMP] Sign in with Google'),
          ),
        ],
      ),
    );
  }
}
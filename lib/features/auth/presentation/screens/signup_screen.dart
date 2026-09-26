import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/auth_providers.dart';
import '../../domain/auth_failure.dart';
import '../../domain/auth_validation.dart';

/// Email/password account creation. Collects username + credentials,
/// creates the Firebase account with the existing repository, then stores
/// the username through the existing profile mechanism — the same fields
/// and rules as the Google username flow, gathered up front.
///
/// Routing stays with _AuthGate: after a successful signup Firebase
/// reports signed-in, the pushed route is popped, and the gate shows
/// UsernameScreen (if the username save failed) or the dashboard.
/// This screen never navigates anywhere except back to login.
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _createAccount() async {
    final usernameError = validateUsername(_usernameController.text);
    if (usernameError != null) {
      setState(() => _error = usernameError);
      return;
    }
    final emailError = validateEmail(_emailController.text);
    if (emailError != null) {
      setState(() => _error = emailError);
      return;
    }
    final passwordError = validatePassword(_passwordController.text);
    if (passwordError != null) {
      setState(() => _error = passwordError);
      return;
    }
    if (_confirmController.text != _passwordController.text) {
      setState(() => _error = "Passwords don't match.");
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = ref.read(authRepositoryProvider);
      final credential = await repo.signUpWithEmail(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      final uid = credential.user?.uid;
      if (uid == null || !mounted) {
        // Account creation returned no user: never pretend signup
        // succeeded. The rider stays here with a visible error.
        if (mounted) {
          setState(
            () => _error =
                "We couldn't complete signup. "
                'Please try again.',
          );
        }
        return;
      }
      try {
        await ref
            .read(userProfileRepositoryProvider)
            .setUsername(uid: uid, username: _usernameController.text.trim());
      } catch (_) {
        // The Firebase account now exists but the username did not save.
        // Say so plainly: _AuthGate will route to email verification
        // first, then to UsernameScreen, where the rider can finish
        // setup, instead of the dashboard.
        if (mounted) {
          setState(
            () => _error =
                'Account created, but your username '
                "couldn't be saved. You'll verify your email first, "
                'then be asked for it.',
          );
        }
        return;
      }
      // Signed in with username stored: send Firebase's built-in
      // verification email, then leave navigation to _AuthGate (which
      // routes unverified email/password users to VerifyEmailScreen).
      try {
        await repo.sendEmailVerification();
      } catch (_) {
        // The account and username exist; only the email send failed.
        // Stay visible with an actionable error instead of pretending
        // a link was sent: back → login → sign in lands on the verify
        // screen, where Resend retries. Never delete the account over a
        // failed send.
        if (mounted) {
          setState(
            () => _error =
                "We couldn't send the verification email. "
                'Go back, sign in, and use Resend on the '
                'verification screen.',
          );
        }
        return;
      }
      if (mounted) Navigator.of(context).pop();
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      // Never expose raw Firebase exception text to the rider.
      if (mounted) {
        setState(
          () => _error =
              "We couldn't create your account. "
              'Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _continueWithGoogle() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref.read(authRepositoryProvider).signInWithGoogle();
      if (result == null) {
        // Cancellation is not a failure: stay put with a gentle note.
        if (mounted) setState(() => _error = 'Google sign-in was cancelled.');
        return;
      }
      // Signed in: leave navigation to _AuthGate.
      if (mounted) Navigator.of(context).pop();
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      // Never expose raw Firebase/Google exception text to the rider.
      if (mounted) {
        setState(
          () => _error =
              "We couldn't sign you in with Google. "
              'Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create account')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _usernameController,
              decoration: const InputDecoration(
                labelText: 'Username',
                hintText: 'e.g. sanmith',
              ),
              textInputAction: TextInputAction.next,
              enabled: !_busy,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _emailController,
              decoration: const InputDecoration(labelText: 'Email'),
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              enabled: !_busy,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _passwordController,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
              textInputAction: TextInputAction.next,
              enabled: !_busy,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _confirmController,
              decoration: const InputDecoration(labelText: 'Confirm password'),
              obscureText: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _busy ? null : _createAccount(),
              enabled: !_busy,
            ),
            const SizedBox(height: 16),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            ElevatedButton(
              onPressed: _busy ? null : _createAccount,
              child: _busy
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Create account'),
            ),
            const SizedBox(height: 16),
            const Row(
              children: [
                Expanded(child: Divider()),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text('OR', style: TextStyle(color: Colors.grey)),
                ),
                Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _busy ? null : _continueWithGoogle,
              child: const Text('Continue with Google'),
            ),
          ],
        ),
      ),
    );
  }
}

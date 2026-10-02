import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/database_provider.dart';
import '../../domain/auth_failure.dart';
import '../../domain/sign_out_guard.dart';
import '../providers/auth_providers.dart';

/// Email verification gate for email/password users, using Firebase's
/// built-in verification link flow (no custom OTP anywhere).
///
/// Shown by _AuthGate when a signed-in email/password user is not yet
/// verified. The rider opens the link from their inbox, returns here,
/// and taps "I've verified my email", which reloads the Firebase user
/// before checking `emailVerified` — Firebase Auth remains the single
/// authority, no local verified flag exists.
///
/// Resend uses Firebase's `sendEmailVerification()` with a client-side
/// 60-second cooldown against accidental double-taps. Sign-out runs the
/// standard T-110 guarded sequence (dirty check → refuse or wipe, never
/// a silent destroy), exactly like the dashboard sign-out minus the sync
/// triggers, which are not running on this screen.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({
    super.key,
    required this.uid,
    required this.email,
    this.onBeforeSignOut,
  });

  final String uid;
  final String email;

  /// T-315 hook: runs before the guarded sign-out sequence so scheduled
  /// notifications are cancelled while their snapshot rows still exist.
  /// Wired by the composition root; null keeps historical behavior.
  final Future<void> Function()? onBeforeSignOut;

  @override
  ConsumerState<VerifyEmailScreen> createState() =>
      _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  static const _resendCooldown = Duration(seconds: 60);

  String? _error;
  String? _status;
  bool _checking = false;
  bool _sending = false;
  bool _signingOut = false;
  DateTime? _resendAvailableAt;
  Timer? _timer;
  int _nowMs = DateTime.now().millisecondsSinceEpoch;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  bool get _cooldownActive =>
      _resendAvailableAt != null &&
      _nowMs < _resendAvailableAt!.millisecondsSinceEpoch;

  int get _cooldownRemainingSec {
    if (!_cooldownActive) return 0;
    final remaining =
        (_resendAvailableAt!.millisecondsSinceEpoch - _nowMs) ~/ 1000;
    return remaining.clamp(1, 3600);
  }

  void _startCooldownTimer() {
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (!_cooldownActive) {
        _timer?.cancel();
        _timer = null;
      }
      setState(() => _nowMs = DateTime.now().millisecondsSinceEpoch);
    });
  }

  Future<void> _checkVerified() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final verified =
          await ref.read(authRepositoryProvider).refreshEmailVerified();
      if (!mounted) return;
      if (verified) {
        // Firebase confirms verification: refresh the gate's source of
        // truth so it re-evaluates and routes onward. Never set a local
        // verified flag — Firebase Auth remains authoritative.
        ref.invalidate(emailVerifiedProvider(widget.uid));
        return;
      }
      setState(
        () => _error =
            'Not verified yet. Open the link in your email, then try again.',
      );
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      // Never expose raw Firebase exception text to the rider.
      if (mounted) {
        setState(
          () => _error = 'Verification service is unavailable. '
              'Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _resend() async {
    if (_sending || _cooldownActive) return;
    setState(() {
      _sending = true;
      _error = null;
      _status = null;
    });
    try {
      await ref.read(authRepositoryProvider).sendEmailVerification();
      if (!mounted) return;
      setState(() {
        _status = 'Verification link sent to ${widget.email}.';
        _resendAvailableAt = DateTime.now().add(_resendCooldown);
      });
      _startCooldownTimer();
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Verification service is unavailable. '
              'Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _signOut() async {
    setState(() {
      _signingOut = true;
      _error = null;
    });
    // T-315: cancel scheduled notifications before the guarded wipe.
    // Settings survive a refusal: cancelForUser clears derived state
    // only; the successful wipe clears settings via clearRiderData.
    try {
      await widget.onBeforeSignOut?.call();
    } catch (_) {
      // Best-effort; the wipe below still removes snapshot rows.
    }
    try {
      final db = ref.read(appDatabaseProvider);
      final auth = ref.read(authRepositoryProvider);
      // Same T-110 guarded sequence as the dashboard sign-out, minus the
      // sync triggers (none are running on this screen): dirty-check →
      // refuse visibly, or wipe-then-sign-out atomically under one
      // rider-write acquisition. Never a silent destroy.
      final guard = SignOutGuard(
        dirtyRiderData: () => db.dirtyRiderData(widget.uid),
        clearRiderData: db.clearRiderData,
        signOut: auth.signOut,
      );
      final result = await db.runRiderWrite(guard.call);
      if (!mounted) return;
      if (result.refusal != null) {
        setState(() => _error = result.refusal);
      }
      // Success → authState null → _AuthGate routes to login.
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _checking || _sending || _signingOut;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 48),
          const Text(
            'Verify your email',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Open the verification link sent to\n${widget.email},\n'
            'then tap below. No link yet? Use Resend.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 32),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red),
              ),
            ),
          if (_status != null && _error == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _status!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey),
              ),
            ),
          ElevatedButton(
            onPressed: busy ? null : _checkVerified,
            child: _checking
                ? const SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text("I've verified my email"),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: (busy || _cooldownActive) ? null : _resend,
            child: _sending
                ? const SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    _cooldownActive
                        ? 'Resend in ${_cooldownRemainingSec}s'
                        : 'Resend verification email',
                  ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: busy ? null : _signOut,
            child: _signingOut
                ? const SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Sign out'),
          ),
        ],
      ),
    );
  }
}

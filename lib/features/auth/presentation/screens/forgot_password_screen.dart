import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/auth_providers.dart';
import '../../domain/auth_failure.dart';
import '../../domain/auth_validation.dart';
import '../widgets/auth_chrome.dart';

/// Password reset request: the rider enters their account email, Firebase
/// sends the reset link, and this screen confirms what to do next.
///
/// Routing stays with the auth gate: this screen never signs anyone in and
/// never navigates except back to login. Anti-enumeration: an unknown email
/// shows the same confirmation as a known one, so the UI never reveals
/// whether an account exists for the address.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen>
    with SingleTickerProviderStateMixin {
  final _emailController = TextEditingController();
  final _emailFocus = FocusNode();

  /// Slow infinite wheel rotation, same as the sibling auth screens.
  late final AnimationController _wheelController;
  String? _error;
  String? _sentTo;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _wheelController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
    _emailFocus.addListener(_onFocus);
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _wheelController.dispose();
    _emailFocus.removeListener(_onFocus);
    _emailFocus.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _sendResetEmail() async {
    final emailError = validateEmail(_emailController.text);
    if (emailError != null) {
      setState(() => _error = emailError);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final email = _emailController.text.trim();
      await ref
          .read(authRepositoryProvider)
          .sendPasswordResetEmail(email: email);
      if (!mounted) return;
      setState(() => _sentTo = email);
    } on AuthFailure catch (e) {
      if (!mounted) return;
      // Unknown address must look identical to success: revealing
      // account existence would let anyone probe registered emails.
      // (AuthFailure maps user-not-found to 'invalid-credential'.)
      if (e.code == 'invalid-credential') {
        setState(() => _sentTo = _emailController.text.trim());
        return;
      }
      setState(() => _error = e.message);
    } catch (_) {
      // Never expose raw Firebase exception text to the rider.
      if (mounted) {
        setState(
          () => _error =
              "We couldn't send the reset email. "
              'Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScreenShell(
      wheelAnimation: _wheelController,
      children: [
        const SizedBox(height: 20),
        const MainstndBrand(),
        const Spacer(flex: 2),
        const SizedBox(height: 16),
        if (_sentTo == null) ...[
          const AuthHeading(
            title: 'Reset password',
            subtitle: 'Enter your account email to receive reset instructions.',
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: authCardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AuthFieldLabel('Email'),
                const SizedBox(height: 6),
                TextField(
                  controller: _emailController,
                  focusNode: _emailFocus,
                  decoration: authFieldDecoration(
                    hint: 'Enter your email',
                    fillColor: AuthColors.loginFieldFill,
                    focused: _emailFocus.hasFocus,
                    icon: Icons.email_outlined,
                  ),
                  style: const TextStyle(color: AuthColors.primaryText),
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _busy ? null : _sendResetEmail(),
                  enabled: !_busy,
                ),
                const SizedBox(height: 12),
                if (_error != null) AuthErrorBanner(message: _error!),
                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _busy ? null : _sendResetEmail,
                    style: authPrimaryButtonStyle(),
                    child: _busy
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AuthColors.onAccent,
                            ),
                          )
                        : const Text('Send reset email'),
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          const AuthHeading(
            title: 'Check your email',
            subtitle: 'Password reset instructions are on their way.',
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: authCardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'If an account exists for $_sentTo, reset instructions '
                  'were sent there. Open the link in the email to choose '
                  'a new password, then return here to sign in.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AuthColors.primaryText),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: authPrimaryButtonStyle(),
                    child: const Text('Back to sign in'),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        AuthBottomLink(
          leading: 'Remembered your password? ',
          actionLabel: 'Sign in',
          onPressed: () => Navigator.of(context).pop(),
        ),
        const Spacer(),
        const SizedBox(height: 8),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/auth_providers.dart';
import '../../domain/auth_failure.dart';
import '../../domain/auth_validation.dart';
import '../widgets/auth_chrome.dart';
import 'forgot_password_screen.dart';
import 'signup_screen.dart';

/// Real signed-out experience: email/password sign-in plus Google OAuth.
/// Tapping Continue with Google runs the existing
/// `AuthRepository.signInWithGoogle()`; navigation happens exclusively
/// through `authStateChangesProvider`, never by this screen. The Create
/// account link pushes [SignupScreen]; successful signup pops back and
/// the gate routes onward.
///
/// Visuals come from the shared auth chrome ([AuthScreenShell] and
/// friends), of which this screen is the source of truth. All auth logic,
/// validation, controllers, loading/error handling below is unchanged.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  /// Slow infinite wheel rotation (one shared controller: both wheels turn
  /// at the same speed; only the wheel subtrees rebuild on tick).
  late final AnimationController _wheelController;
  String? _error;
  bool _busy = false;
  bool _obscured = true;

  @override
  void initState() {
    super.initState();
    _wheelController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
    _emailFocus.addListener(_onFocus);
    _passwordFocus.addListener(_onFocus);
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _wheelController.dispose();
    _emailFocus.removeListener(_onFocus);
    _passwordFocus.removeListener(_onFocus);
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    final emailError = validateEmail(_emailController.text);
    if (emailError != null) {
      setState(() => _error = emailError);
      return;
    }
    if (_passwordController.text.isEmpty) {
      setState(() => _error = 'Enter your password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .signInWithEmail(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
      // Signed in: authStateChanges fires and _AuthGate routes onward.
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      // Never expose raw Firebase exception text to the rider.
      if (mounted) {
        setState(
          () => _error =
              "We couldn't sign you in. "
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
      // Cancellation is not a failure: stay put with a gentle note.
      if (result == null && mounted) {
        setState(() => _error = 'Google sign-in was cancelled.');
      }
      // Otherwise authStateChanges fires and _AuthGate routes onward.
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
    return AuthScreenShell(
      wheelAnimation: _wheelController,
      children: [
        const SizedBox(height: 20),
        const MainstndBrand(),
        // Top share of the slack: balances tall screens without
        // shifting the whole screen downward.
        const Spacer(flex: 2),
        const SizedBox(height: 16),
        const AuthHeading(
          title: 'Welcome back',
          subtitle: 'Sign in to continue your ride.',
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
                textInputAction: TextInputAction.next,
                enabled: !_busy,
              ),
              const SizedBox(height: 12),
              const AuthFieldLabel('Password'),
              const SizedBox(height: 6),
              TextField(
                controller: _passwordController,
                focusNode: _passwordFocus,
                decoration: authFieldDecoration(
                  hint: 'Enter your password',
                  fillColor: AuthColors.loginFieldFill,
                  focused: _passwordFocus.hasFocus,
                  icon: Icons.lock_outlined,
                  suffix: IconButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _obscured = !_obscured),
                    icon: Icon(
                      _obscured
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: AuthColors.muted,
                    ),
                  ),
                ),
                style: const TextStyle(color: AuthColors.primaryText),
                obscureText: _obscured,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _busy ? null : _signIn(),
                enabled: !_busy,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _busy
                      ? null
                      : () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const ForgotPasswordScreen(),
                            ),
                          ),
                  style: TextButton.styleFrom(
                    foregroundColor: AuthColors.muted,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Forgot password?'),
                ),
              ),
              const SizedBox(height: 12),
              if (_error != null) AuthErrorBanner(message: _error!),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _busy ? null : _signIn,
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
                      : const Text('Sign in'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const AuthDivider(),
        const SizedBox(height: 14),
        // Google-branded button: white surface, multicolor G painted
        // locally (no new dependency). Calls the existing
        // _continueWithGoogle() unchanged.
        SizedBox(
          height: 58,
          child: ElevatedButton(
            onPressed: _busy ? null : _continueWithGoogle,
            style: authGoogleButtonStyle(),
            child: _busy
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AuthColors.googleText,
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Image.asset(
                        'assets/images/google_g.png',
                        width: 24,
                        height: 24,
                      ),
                      const SizedBox(width: 12),
                      const Text('Continue with Google'),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 14),
        AuthBottomLink(
          leading: "Don't have an account? ",
          actionLabel: 'Create account',
          onPressed: _busy
              ? null
              : () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const SignupScreen())),
        ),
        // Bottom share stays smaller than the top share, so no dead zone
        // sits above the navigation bar.
        const Spacer(),
        const SizedBox(height: 8),
      ],
    );
  }
}

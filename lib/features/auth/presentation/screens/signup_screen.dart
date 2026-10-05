import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/auth_providers.dart';
import '../../domain/auth_failure.dart';
import '../../domain/auth_validation.dart';
import '../widgets/auth_chrome.dart';

/// Email/password account creation. Collects username + credentials,
/// creates the Firebase account with the existing repository, then stores
/// the username through the existing profile mechanism — the same fields
/// and rules as the Google username flow, gathered up front.
///
/// Routing stays with _AuthGate: after a successful signup Firebase
/// reports signed-in, the pushed route is popped, and the gate shows
/// UsernameScreen (if the username save failed) or the dashboard.
/// This screen never navigates anywhere except back to login.
///
/// Visuals come from the shared auth chrome (Login is the source of
/// truth). All account-creation logic below is unchanged.
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen>
    with SingleTickerProviderStateMixin {
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _usernameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();

  /// Slow infinite wheel rotation (one shared controller: both wheels turn
  /// at the same speed; only the wheel subtrees rebuild on tick).
  late final AnimationController _wheelController;
  String? _error;
  bool _busy = false;
  bool _obscured = true;
  bool _confirmObscured = true;

  @override
  void initState() {
    super.initState();
    _wheelController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
    _usernameFocus.addListener(_onFocus);
    _emailFocus.addListener(_onFocus);
    _passwordFocus.addListener(_onFocus);
    _confirmFocus.addListener(_onFocus);
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _wheelController.dispose();
    _usernameFocus.removeListener(_onFocus);
    _emailFocus.removeListener(_onFocus);
    _passwordFocus.removeListener(_onFocus);
    _confirmFocus.removeListener(_onFocus);
    _usernameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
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
    return AuthScreenShell(
      wheelAnimation: _wheelController,
      children: [
        const SizedBox(height: 0),
        // Back stays functional (this route was pushed from Login) while
        // blending into the continuous background — no separate app bar.
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back, color: AuthColors.primaryText),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
          ),
        ),
        const MainstndBrand(compact: true),
        // Top share of the slack: balances tall screens without
        // shifting the whole screen downward.
        const Spacer(),
        const SizedBox(height: 4),
        const Text(
          'Create your account',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AuthColors.primaryText,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: authCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AuthFieldLabel('Username'),
              const SizedBox(height: 4),
              TextField(
                controller: _usernameController,
                focusNode: _usernameFocus,
                decoration: authFieldDecoration(
                  hint: 'Enter your username',
                  fillColor: AuthColors.loginFieldFill,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  focused: _usernameFocus.hasFocus,
                  icon: Icons.person_outlined,
                ),
                style: const TextStyle(color: AuthColors.primaryText),
                textInputAction: TextInputAction.next,
                enabled: !_busy,
              ),
              const SizedBox(height: 7),
              const AuthFieldLabel('Email'),
              const SizedBox(height: 4),
              TextField(
                controller: _emailController,
                focusNode: _emailFocus,
                decoration: authFieldDecoration(
                  hint: 'Enter your email',
                  fillColor: AuthColors.loginFieldFill,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  focused: _emailFocus.hasFocus,
                  icon: Icons.email_outlined,
                ),
                style: const TextStyle(color: AuthColors.primaryText),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                enabled: !_busy,
              ),
              const SizedBox(height: 7),
              const AuthFieldLabel('Password'),
              const SizedBox(height: 4),
              TextField(
                controller: _passwordController,
                focusNode: _passwordFocus,
                decoration: authFieldDecoration(
                  hint: 'Enter your password',
                  fillColor: AuthColors.loginFieldFill,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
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
                textInputAction: TextInputAction.next,
                enabled: !_busy,
              ),
              const SizedBox(height: 7),
              const AuthFieldLabel('Confirm password'),
              const SizedBox(height: 4),
              TextField(
                controller: _confirmController,
                focusNode: _confirmFocus,
                decoration: authFieldDecoration(
                  hint: 'Confirm your password',
                  fillColor: AuthColors.loginFieldFill,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  focused: _confirmFocus.hasFocus,
                  icon: Icons.lock_outlined,
                  suffix: IconButton(
                    onPressed: _busy
                        ? null
                        : () => setState(
                            () => _confirmObscured = !_confirmObscured,
                          ),
                    icon: Icon(
                      _confirmObscured
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: AuthColors.muted,
                    ),
                  ),
                ),
                style: const TextStyle(color: AuthColors.primaryText),
                obscureText: _confirmObscured,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _busy ? null : _createAccount(),
                enabled: !_busy,
              ),
              const SizedBox(height: 10),
              if (_error != null) AuthErrorBanner(message: _error!),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _busy ? null : _createAccount,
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
                      : const Text('Create account'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const AuthDivider(),
        const SizedBox(height: 8),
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
        const SizedBox(height: 6),
        AuthBottomLink(
          leading: 'Already have an account? ',
          actionLabel: 'Sign in',
          onPressed: () => Navigator.of(context).pop(),
        ),
        // Bottom share stays smaller than the top share, so no dead zone
        // sits above the navigation bar.
        const Spacer(),
        const SizedBox(height: 2),
      ],
    );
  }
}

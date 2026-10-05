import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/auth_providers.dart';
import '../../domain/auth_validation.dart';
import '../widgets/auth_chrome.dart';

/// First-time setup: the rider picks their MainStnd username after Google
/// OAuth. The username is an application profile field (saved under the
/// Firebase UID) — never a credential. Saving flips `usernameProvider`,
/// which routes onward; this screen never navigates itself.
///
/// Visuals come from the shared auth chrome (Login is the source of
/// truth). All profile logic below is unchanged.
class UsernameScreen extends ConsumerStatefulWidget {
  const UsernameScreen({super.key, required this.uid});

  final String uid;

  @override
  ConsumerState<UsernameScreen> createState() => _UsernameScreenState();
}

class _UsernameScreenState extends ConsumerState<UsernameScreen>
    with SingleTickerProviderStateMixin {
  final _controller = TextEditingController();
  final _usernameFocus = FocusNode();

  /// Slow infinite wheel rotation (one shared controller: both wheels turn
  /// at the same speed; only the wheel subtrees rebuild on tick).
  late final AnimationController _wheelController;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _wheelController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
    _usernameFocus.addListener(_onFocus);
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _wheelController.dispose();
    _usernameFocus.removeListener(_onFocus);
    _usernameFocus.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final validationError = validateUsername(_controller.text);
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(userProfileRepositoryProvider)
          .setUsername(uid: widget.uid, username: _controller.text.trim());
      // usernameProvider emits the saved value and _AuthGate routes onward.
    } catch (_) {
      // Never expose raw Firestore exception text to the rider.
      if (mounted) {
        setState(
          () => _error = "Couldn't save your username. Please try again.",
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
        const SizedBox(height: 36),
        const MainstndBrand(),
        // Top share of the slack: balances tall screens without
        // shifting the whole screen downward.
        const Spacer(flex: 2),
        const SizedBox(height: 8),
        const AuthHeading(
          title: 'Set up your profile',
          subtitle:
              'Choose a username to personalize your MainStnd experience.',
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: authCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AuthFieldLabel('Username'),
              const SizedBox(height: 6),
              TextField(
                controller: _controller,
                focusNode: _usernameFocus,
                decoration: authFieldDecoration(
                  hint: 'Enter your username',
                  fillColor: AuthColors.loginFieldFill,
                  focused: _usernameFocus.hasFocus,
                  icon: Icons.person_outlined,
                ),
                style: const TextStyle(color: AuthColors.primaryText),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _busy ? null : _continue(),
                enabled: !_busy,
              ),
              const SizedBox(height: 12),
              if (_error != null) AuthErrorBanner(message: _error!),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _busy ? null : _continue,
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
                      : const Text('Continue'),
                ),
              ),
            ],
          ),
        ),
        // Bottom share stays smaller than the top share, so no dead zone
        // sits above the navigation bar.
        const Spacer(),
        const SizedBox(height: 8),
      ],
    );
  }
}

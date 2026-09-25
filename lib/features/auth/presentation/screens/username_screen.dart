import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/auth_providers.dart';
import '../../domain/auth_validation.dart';

/// First-time setup: the rider picks their MainStnd username after Google
/// OAuth. The username is an application profile field (saved under the
/// Firebase UID) — never a credential. Saving flips `usernameProvider`,
/// which routes onward; this screen never navigates itself.
class UsernameScreen extends ConsumerStatefulWidget {
  const UsernameScreen({super.key, required this.uid});

  final String uid;

  @override
  ConsumerState<UsernameScreen> createState() => _UsernameScreenState();
}

class _UsernameScreenState extends ConsumerState<UsernameScreen> {
  final _controller = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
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
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 48),
          const Text(
            'Welcome to MainStnd',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Choose your username',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 32),
          TextField(
            controller: _controller,
            decoration: const InputDecoration(
              labelText: 'Username',
              hintText: 'e.g. sanmith',
            ),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _busy ? null : _continue(),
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
            onPressed: _busy ? null : _continue,
            child: _busy
                ? const SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Continue'),
          ),
        ],
      ),
    );
  }
}

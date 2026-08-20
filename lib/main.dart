import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_options.dart';
import 'features/auth/presentation/providers/auth_providers.dart';
import 'spikes/gps_spike_android.dart';
import 'spikes/mappls_routing_spike.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final container = ProviderContainer();
  await container.read(authRepositoryProvider).initialize();

  runApp(
    UncontrolledProviderScope(container: container, child: const MainStndApp()),
  );
}

class MainStndApp extends StatelessWidget {
  const MainStndApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MainStnd',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.deepOrange, useMaterial3: true),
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
      data: (user) => Scaffold(
        appBar: AppBar(title: const Text('MainStnd')),
        body: Center(
          child: Text(
            user == null
                ? 'Signed out — auth repository is wired and ready.\n\n'
                      'Next: build real login UI.'
                : 'Signed in as ${user.uid}\n\n'
                      'Check Firestore console — a /users/${user.uid} '
                      'profile should exist.',
            textAlign: TextAlign.center,
          ),
        ),
        // TEMPORARY — remove once GPS Reliability Spike and Mappls
        // SDK Spike are both done.
        floatingActionButton: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            FloatingActionButton.extended(
              heroTag: 'mappls_spike_fab',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const MapplsSpikeScreen()),
              ),
              label: const Text('Mappls Spike'),
              icon: const Icon(Icons.map),
            ),
            const SizedBox(height: 12),
            FloatingActionButton.extended(
              heroTag: 'gps_spike_fab',
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const GpsSpikeScreen())),
              label: const Text('GPS Spike'),
              icon: const Icon(Icons.gps_fixed),
            ),
          ],
        ),
      ),

      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (err, stack) =>
          Scaffold(body: Center(child: Text('Auth error: $err'))),
    );
  }
}

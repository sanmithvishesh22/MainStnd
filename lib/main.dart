import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_options.dart';
import 'features/auth/presentation/providers/auth_providers.dart';
import 'features/map/presentation/screens/map_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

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

class _AuthGate extends ConsumerWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(userProfileBootstrapProvider);

    final authState = ref.watch(authStateChangesProvider);

    return authState.when(
      data: (user) => user == null
          ? Scaffold(
              appBar: AppBar(title: const Text('MainStnd')),
              body: const Center(
                child: Text('Signed out — please sign in.'),
              ),
            )
          : const MapScreen(),
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (err, stack) => Scaffold(
        body: Center(child: Text('Auth error: $err')),
      ),
    );
  }
}
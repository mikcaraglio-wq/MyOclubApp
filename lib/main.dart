import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'screens/auth_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!AppConfig.isConfigured) {
    runApp(const _ConfigMissingApp());
    return;
  }

  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    anonKey: AppConfig.supabaseAnonKey,
  );
  runApp(const MyOclubApp());
}

class MyOclubApp extends StatelessWidget {
  const MyOclubApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MyOclub',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFFE5631A), // orienteering orange
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}

class _ConfigMissingApp extends StatelessWidget {
  const _ConfigMissingApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Supabase settings are missing.\n\n'
              'Run the app with:\n'
              'flutter run -d chrome --dart-define-from-file=env.json\n\n'
              'See README.md for how to create env.json.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

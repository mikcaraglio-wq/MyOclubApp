import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'l10n/l10n.dart';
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
  await loadLanguage();
  runApp(const MyOclubApp());
}

class MyOclubApp extends StatefulWidget {
  const MyOclubApp({super.key});

  @override
  State<MyOclubApp> createState() => _MyOclubAppState();
}

class _MyOclubAppState extends State<MyOclubApp> {
  @override
  void initState() {
    super.initState();
    appLanguage.addListener(_rebuildAll);
  }

  @override
  void dispose() {
    appLanguage.removeListener(_rebuildAll);
    super.dispose();
  }

  /// The language has changed: builds every open screen again, so that each
  /// tr() is read in the new language. What was typed or opened stays.
  void _rebuildAll() {
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }

    rebuild(context as Element);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MyOclub',
      debugShowCheckedModeBanner: false,
      // The texts of Flutter itself, e.g. in the date picker.
      locale: Locale(appLanguage.value),
      supportedLocales: [for (final code in languages.keys) Locale(code)],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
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

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'club_picker_screen.dart';
import 'sign_in_screen.dart';

/// Shows the sign-in screen or the app, and switches automatically when the
/// user logs in or out.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, _) {
        final session = auth.currentSession;
        if (session == null) return const SignInScreen();
        return ClubPickerScreen(key: ValueKey(session.user.id));
      },
    );
  }
}

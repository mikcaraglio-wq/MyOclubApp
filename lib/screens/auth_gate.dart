import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../ui/helpers.dart';
import 'club_picker_screen.dart';
import 'invite_screen.dart';
import 'sign_in_screen.dart';

/// Shows the invitation, the sign-in screen or the app, and switches
/// automatically when the user logs in or out.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  /// Set when the app was opened with a login link, until it is dealt with.
  String? _invite = inviteTokenFrom(Uri.base);

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, _) {
        final session = auth.currentSession;
        final invite = _invite;
        if (invite != null) {
          return InviteScreen(
            token: invite,
            email: session?.user.email,
            signedIn: session != null,
            onDone: () => setState(() => _invite = null),
          );
        }
        if (session == null) return const SignInScreen();
        return ClubPickerScreen(key: ValueKey(session.user.id));
      },
    );
  }
}

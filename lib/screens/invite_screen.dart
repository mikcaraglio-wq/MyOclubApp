import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../l10n/l10n.dart';
import '../ui/helpers.dart';
import 'sign_in_screen.dart';

/// Opened from a personal login link: the person creates an account or signs
/// in, then confirms that this login belongs to the profile.
class InviteScreen extends StatefulWidget {
  final String token;
  final bool signedIn;
  final String? email;

  /// Called when the app should continue without the invitation.
  final VoidCallback onDone;

  const InviteScreen({
    super.key,
    required this.token,
    required this.signedIn,
    required this.onDone,
    this.email,
  });

  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  final _repo = Repo.instance;
  late Future<ProfileInvite?> _invite;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _invite = _load();
  }

  Future<ProfileInvite?> _load() async {
    final invite = await _repo.previewProfileLink(widget.token);
    // E.g. the page was reloaded after connecting: just open the app.
    if (invite == null && mounted && widget.signedIn) widget.onDone();
    return invite;
  }

  Future<void> _connect() async {
    setState(() => _busy = true);
    try {
      await _repo.acceptProfileLink(widget.token);
      if (mounted) widget.onDone();
    } catch (e) {
      if (mounted) {
        showError(context, e);
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ProfileInvite?>(
      future: _invite,
      builder: (context, snap) {
        if (snap.hasError) {
          return _message([
            Text(errorText(snap.error!), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => setState(() { _invite = _load(); }),
              child: Text(tr('Try again')),
            ),
          ]);
        }
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        final invite = snap.data;
        if (invite == null) {
          return _message([
            Text(
              tr('This link has already been used or is no longer valid. If you '
              'have connected your login, just sign in. Otherwise ask your '
              'club admin for a new link.'),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
                onPressed: widget.onDone, child: Text(tr('Continue'))),
          ]);
        }
        if (!widget.signedIn) return SignInScreen(invite: invite);

        return _message([
          Text(tr('Are you {0}?', [invite.fullName]),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          Text(
            tr('This connects {0} to the profile of {1} in {2}.',
                [widget.email ?? tr('your login'), invite.fullName, invite.clubName]),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _connect,
            child: Text(tr('Yes, connect')),
          ),
          TextButton(
            onPressed:
                _busy ? null : () => Supabase.instance.client.auth.signOut(),
            child: Text(tr('Use a different account')),
          ),
          TextButton(
            onPressed: _busy ? null : widget.onDone,
            child: Text(tr('Not now')),
          ),
        ]);
      },
    );
  }

  Widget _message(List<Widget> children) => Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      );
}

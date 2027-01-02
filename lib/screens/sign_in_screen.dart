import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/models.dart';
import '../l10n/l10n.dart';
import '../ui/helpers.dart';
import 'reset_password_screen.dart';

/// Sign in, or create an account when the person comes from a login link
/// ([invite]). Without a link there is no sign-up.
class SignInScreen extends StatefulWidget {
  final ProfileInvite? invite;
  const SignInScreen({super.key, this.invite});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late bool _signUp = widget.invite != null;
  bool _busy = false;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final auth = Supabase.instance.client.auth;
    try {
      if (_signUp) {
        final res = await auth.signUp(
          email: _email.text.trim(),
          password: _password.text,
          data: {'display_name': widget.invite!.fullName},
          // The confirmation email brings the person back to this invitation.
          emailRedirectTo: inviteLink(widget.invite!.token),
        );
        if (res.session == null && mounted) {
          showInfo(context,
              tr('Account created. Check your email to confirm it, then sign in '
              'here to finish.'));
          setState(() => _signUp = false);
        }
      } else {
        await auth.signInWithPassword(
          email: _email.text.trim(),
          password: _password.text,
        );
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _resetPassword() => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ResetPasswordScreen(email: _email.text.trim()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final invite = widget.invite;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.explore,
                      size: 64, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: 8),
                  Text('MyOclub',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 24),
                  if (invite != null) ...[
                    Text(
                      tr("You're invited to {0} "
                      'as {1}', [invite.clubName, invite.fullName]),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: InputDecoration(labelText: tr('Email')),
                    validator: (v) => (v == null || !v.contains('@'))
                        ? tr('Enter a valid email')
                        : null,
                  ),
                  TextFormField(
                    controller: _password,
                    obscureText: true,
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(labelText: tr('Password')),
                    validator: (v) => (v == null || v.length < 8)
                        ? tr('At least 8 characters')
                        : null,
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: Text(_signUp ? tr('Create account') : tr('Sign in')),
                  ),
                  if (invite != null)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _signUp = !_signUp),
                      child: Text(_signUp
                          ? tr('I already have an account')
                          : tr('New here? Create an account')),
                    ),
                  if (!_signUp)
                    TextButton(
                      onPressed: _busy ? null : _resetPassword,
                      child: Text(tr('Forgot password?')),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

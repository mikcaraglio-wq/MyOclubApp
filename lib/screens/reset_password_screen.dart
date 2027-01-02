import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/l10n.dart';
import '../ui/helpers.dart';

/// "Forgot password?": sends a code by email, then asks for the code and the
/// new password.
///
/// A code and not a link, because a link only works in the browser that asked
/// for it, and the mail app often opens another one than the installed app.
/// The code is `{{ .Token }}` in the Supabase "Reset password" email template
/// (see README, "Emails").
class ResetPasswordScreen extends StatefulWidget {
  /// The email already typed on the sign-in screen, if any.
  final String email;
  const ResetPasswordScreen({super.key, this.email = ''});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  final _password = TextEditingController();

  /// False: asking for the email. True: asking for the code and new password.
  bool _haveCode = false;

  /// The code works only once. When it was accepted but the new password was
  /// refused, only the password is tried again.
  bool _codeAccepted = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(GoTrueClient auth) action) async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await action(Supabase.instance.client.auth);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode() => _run((auth) async {
        await auth.resetPasswordForEmail(_email.text.trim());
        if (!mounted) return;
        setState(() => _haveCode = true);
        // Supabase doesn't say whether the account exists, and neither do we.
        showInfo(context,
            tr('If this email has an account, a code is on its way.'));
      });

  Future<void> _savePassword() => _run((auth) async {
        if (!_codeAccepted) {
          // This also signs the person in.
          await auth.verifyOTP(
            type: OtpType.recovery,
            email: _email.text.trim(),
            token: _code.text.trim(),
          );
          if (mounted) setState(() => _codeAccepted = true);
        }
        await auth.updateUser(UserAttributes(password: _password.text));
        if (!mounted) return;
        showInfo(context, tr('Password changed.'));
        Navigator.pop(context);
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Reset password'))),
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
                  Text(_haveCode
                      ? tr('Enter the code from the email and choose a new '
                          'password. Check the spam folder too.')
                      : tr('We send a code to your login email.')),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _email,
                    enabled: !_codeAccepted,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: InputDecoration(labelText: tr('Email')),
                    validator: (v) => (v == null || !v.contains('@'))
                        ? tr('Enter a valid email')
                        : null,
                  ),
                  if (_haveCode) ...[
                    TextFormField(
                      controller: _code,
                      enabled: !_codeAccepted,
                      keyboardType: TextInputType.number,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      decoration:
                          InputDecoration(labelText: tr('Code from the email')),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? tr('Enter the code')
                          : null,
                    ),
                    TextFormField(
                      controller: _password,
                      obscureText: true,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration:
                          InputDecoration(labelText: tr('New password')),
                      validator: (v) => (v == null || v.length < 8)
                          ? tr('At least 8 characters')
                          : null,
                      onFieldSubmitted: (_) => _savePassword(),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed:
                        _busy ? null : (_haveCode ? _savePassword : _sendCode),
                    child: Text(_haveCode ? tr('Save new password') : tr('Send code')),
                  ),
                  // Also useful when the phone closed the app while the
                  // person was reading the email.
                  if (!_codeAccepted)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _haveCode = !_haveCode),
                      child: Text(_haveCode
                          ? tr('Send a new code')
                          : tr('I already have a code')),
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

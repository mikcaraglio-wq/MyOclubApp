import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/notification_repository.dart';
import '../l10n/l10n.dart';

/// Turns database and login errors into a short readable message.
String errorText(Object e) {
  if (e is PostgrestException) return trServer(e.message);
  if (e is AuthException) return trServer(e.message);
  return e.toString();
}

void showError(BuildContext context, Object e) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(errorText(e))));
}

void showInfo(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

/// The link that opens the app on an invitation. [base] is the address the app
/// is running at, so links work wherever the app is published.
String inviteLink(String token, {Uri? base}) => (base ?? Uri.base)
    .replace(queryParameters: {'invite': token})
    .removeFragment()
    .toString();

/// The invitation token in the address the app was opened with, if any.
String? inviteTokenFrom(Uri uri) {
  final token = uri.queryParameters['invite']?.trim();
  return token == null || token.isEmpty ? null : token;
}

/// Shows a person's login link, ready to copy.
Future<void> showLoginLink(
    BuildContext context, String personName, String token) {
  final link = inviteLink(token);
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('Login link for {0}', [personName])),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(link),
          const SizedBox(height: 12),
          Text(tr('Send this link only to {0}. It works once and is '
              'valid for 14 days. Any earlier link no longer works.', [personName])),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: Text(tr('Close'))),
        FilledButton.icon(
          icon: const Icon(Icons.copy),
          label: Text(tr('Copy link')),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: link));
            if (ctx.mounted) Navigator.pop(ctx);
            if (context.mounted) showInfo(context, tr('Link copied.'));
          },
        ),
      ],
    ),
  );
}

/// Asks for a single line of text. Returns null if cancelled.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String label,
  String confirm = 'OK',
  String initial = '',
  TextInputType? keyboardType,
}) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        keyboardType: keyboardType,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: label),
        onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: Text(tr('Cancel'))),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, controller.text.trim()),
          child: Text(confirm),
        ),
      ],
    ),
  );
}

/// Asks before deleting. Returns true when confirmed.
Future<bool> confirmDelete(BuildContext context,
    {required String title, required String message}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Keep'))),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(tr('Delete')),
        ),
      ],
    ),
  );
  return ok == true;
}

String formatEuro(double v) => '€ ${v.abs().toStringAsFixed(2)}';

/// Signs out and closes every screen opened on top of the start screen, so
/// the sign-in screen appears whatever page the user was on.
Future<void> signOut(BuildContext context) async {
  Navigator.of(context).popUntil((route) => route.isFirst);
  try {
    // The next person on this device must not get these notifications.
    await NotificationRepo.instance.forgetDevice();
  } catch (_) {
    // Offline: signing out matters more.
  }
  try {
    await Supabase.instance.client.auth.signOut();
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

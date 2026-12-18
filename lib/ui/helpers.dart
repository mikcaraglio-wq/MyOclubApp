import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Turns database and login errors into a short readable message.
String errorText(Object e) {
  if (e is PostgrestException) return e.message;
  if (e is AuthException) return e.message;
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
      title: Text('Login link for $personName'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(link),
          const SizedBox(height: 12),
          Text('Send this link only to $personName. It works once and is '
              'valid for 14 days. Any earlier link no longer works.'),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        FilledButton.icon(
          icon: const Icon(Icons.copy),
          label: const Text('Copy link'),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: link));
            if (ctx.mounted) Navigator.pop(ctx);
            if (context.mounted) showInfo(context, 'Link copied.');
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
            onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, controller.text.trim()),
          child: Text(confirm),
        ),
      ],
    ),
  );
}

String formatEuro(double v) => '€ ${v.abs().toStringAsFixed(2)}';

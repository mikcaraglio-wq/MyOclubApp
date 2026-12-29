import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myoclub_app/screens/reset_password_screen.dart';
import 'package:myoclub_app/screens/sign_in_screen.dart';

void main() {
  testWidgets('Forgot password: keeps the email, asks for code and password',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SignInScreen()));
    await tester.enterText(find.byType(TextFormField).first, 'a@example.com');
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    expect(find.byType(ResetPasswordScreen), findsOneWidget);
    expect(find.text('a@example.com'), findsOneWidget);
    expect(find.text('New password'), findsNothing);

    await tester.tap(find.text('I already have a code'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save new password'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the code'), findsOneWidget);
    expect(find.text('At least 8 characters'), findsOneWidget);
  });
}

import 'package:flutter/widgets.dart';
import 'package:kizuna/core/config/env.dart';
import 'package:kizuna/demo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kizuna/main.dart' as app;
import 'package:kizuna/features/auth/presentation/pages/register_page.dart';
import 'package:kizuna/features/auth/presentation/pages/forgot_password_page.dart';

void main() {
  if (Env.apiBaseUrl.isEmpty) {
    testWidgets('offline launch opens the demo', (tester) async {
      await app.main();
      await tester.pumpAndSettle();
      expect(find.byType(Demo), findsOneWidget);
    });
    return;
  }
  for (final reset in [true, if (!Env.inviteOnly) false]) {
    testWidgets(
      reset ? 'password reset navigation' : 'registration navigation',
      (tester) async {
        await tester.pumpWidget(const SizedBox.shrink());
        SharedPreferences.setMockInitialValues({});
        FlutterSecureStorage.setMockInitialValues({});
        await app.main();
        await tester.pumpAndSettle();
        expect(find.text('Sign in'), findsOneWidget);
        final link = find.text(
          reset ? 'Forgot password?' : 'New to Kizuna? Create an account',
        );
        await tester.ensureVisible(link);
        await tester.tap(link);
        await tester.pumpAndSettle();
        expect(
          find.byType(reset ? ForgotPasswordPage : RegisterPage),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );
  }
}

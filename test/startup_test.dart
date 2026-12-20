import 'package:kizuna/core/config/env.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kizuna/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kizuna/core/theme/theme_provider.dart';
import 'package:kizuna/features/auth/presentation/pages/register_page.dart';
import 'package:kizuna/features/auth/presentation/pages/forgot_password_page.dart';

void main() {
  for (final reset in [true, if (!Env.inviteOnly) false]) {
    testWidgets(
      reset ? 'password reset navigation' : 'registration navigation',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        FlutterSecureStorage.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
            child: const KizunaApp(),
          ),
        );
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
        if (!reset) {
          final submit = find.widgetWithText(FilledButton, 'Create account');
          expect(tester.widget<FilledButton>(submit).onPressed, isNull);
          final rules = find.text('Community rules');
          await tester.ensureVisible(rules);
          await tester.tap(rules);
          await tester.pumpAndSettle();
          expect(find.text('Close'), findsOneWidget);
          await tester.tap(find.text('Close'));
          await tester.pumpAndSettle();
          final check = find.byType(Checkbox);
          await tester.ensureVisible(check);
          await tester.tap(check);
          await tester.pumpAndSettle();
          expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
        }
      },
    );
  }
}

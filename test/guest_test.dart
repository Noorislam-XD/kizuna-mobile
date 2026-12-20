import 'package:kizuna/features/hub/guest.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kizuna/app.dart';
import 'package:kizuna/core/config/env.dart';
import 'package:kizuna/core/theme/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Guest search, add, update, restart, edit and remove without login',
    (t) async {
      t.view.physicalSize = const Size(360, 740);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({});
      final data = await t.runAsync(
        () => rootBundle.loadString('assets/catalogue.json'),
      );
      final prefs = await SharedPreferences.getInstance();
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      Future<void> start() async {
        await t.pumpWidget(const SizedBox.shrink());
        await t.pumpWidget(
          ProviderScope(
            overrides: [
              guestDataProvider.overrideWith((ref) => Future.value(data!)),
              sharedPreferencesProvider.overrideWithValue(prefs),
            ],
            child: const KizunaApp(),
          ),
        );
        await t.pumpAndSettle();
        if (Env.inviteOnly) {
          expect(find.text('New to Kizuna? Create an account'), findsNothing);
        }
        await tap(find.text('Continue as guest'));
      }

      await start();
      await t.enterText(find.byType(TextField), 'Naru');
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Naruto');
      await t.pumpAndSettle();
      await tap(find.text('Anime'));
      await tap(find.byTooltip('Add Naruto').first);
      await tap(find.byTooltip('Next episode').first);
      await tap(find.text('Manga'));
      await tap(find.byTooltip('Add Naruto').first);
      await tap(find.byTooltip('Next chapter').first);
      await tap(find.text('My list'));
      expect(find.textContaining('Episode 1'), findsOneWidget);
      expect(find.textContaining('Chapter 1'), findsOneWidget);
      await prefs.reload();
      await start();
      expect(find.text('2 saved'), findsOneWidget);
      await tap(find.textContaining('Episode 1'));
      await t.enterText(find.byType(TextField).last, '57');
      await tap(find.text('Save'));
      expect(find.textContaining('Episode 57'), findsOneWidget);
      await tap(find.textContaining('Episode 57'));
      await tap(find.text('Remove'));
      await tap(find.text('Remove'));
      expect(find.text('1 saved'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Sign in'), findsOneWidget);
    },
  );
}

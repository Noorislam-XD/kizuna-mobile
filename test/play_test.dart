import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kizuna/app.dart';
import 'package:kizuna/core/theme/theme_provider.dart';
import 'package:kizuna/features/auth/presentation/controllers/auth_controller.dart';
import 'package:kizuna/features/auth/domain/models/user.dart';
import 'package:kizuna/features/notifications/data/notification_repository.dart';
import 'package:kizuna/features/tracking/data/tracking_repository.dart';
import 'package:kizuna/features/tracking/domain/models/tracking_entry.dart';
import 'package:kizuna/features/anime/data/anime_repository.dart';
import 'package:kizuna/features/manga/data/manga_repository.dart';
import 'package:kizuna/features/hub/play.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TestUser extends AuthController {
  @override
  Future<User> build() async =>
      const User(id: 'sample', username: 'Noor', isVerified: true);
}

final day = <String, dynamic>{
  'level': 1,
  'xp': 10,
  'coins': 10,
  'streak': 1,
  'answered': 0,
  'correct': 0,
  'tracked': false,
  'badges': ['First visit'],
  'day': '2026-12-17',
  'ranked': false,
  'weekly': 0,
  'leaders': [],
  'owned': [],
  'equipped': {},
  'shop': [
    {'id': 'amber', 'slot': 'frame', 'cost': 10, 'name': 'Honey glow'},
    {
      'id': 'festival',
      'slot': 'background',
      'cost': 40,
      'name': 'Lantern festival',
    },
  ],
  'question': {
    'index': 0,
    'prompt': 'What does OST usually mean in anime?',
    'options': [
      'Original soundtrack',
      'Official subtitle track',
      'Opening scene timing',
      'Online story trailer',
    ],
  },
};

void main() {
  testWidgets(
    'Home, daily quiz, private ranking and cosmetics on a compact phone',
    (t) async {
      t.view.physicalSize = const Size(360, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(TestUser.new),
            sharedPreferencesProvider.overrideWithValue(prefs),
            unreadCountProvider.overrideWith((ref) async => 0),
            trendingAnimeProvider.overrideWith((ref) async => []),
            trendingMangaProvider.overrideWith((ref) async => []),
            trackingListProvider(
              TrackingStatus.watching,
            ).overrideWith((ref) async => []),
            playProvider.overrideWith((ref) async => day),
          ],
          child: const KizunaApp(),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Hi, Noor'), findsOneWidget);
      await t.tap(find.text('Daily challenge'));
      await t.pumpAndSettle();
      expect(find.text('Start quiz'), findsOneWidget);
      await t.tap(find.text('Start quiz'));
      await t.pumpAndSettle();
      expect(find.textContaining('Original soundtrack'), findsOneWidget);
      await t.tap(find.text('Ranks'));
      await t.pumpAndSettle();
      expect(
        t.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );
      await t.tap(find.text('Style'));
      await t.pumpAndSettle();
      expect(find.text('Honey glow'), findsOneWidget);
      await t.tap(find.text('Unlock').first);
      await t.pumpAndSettle();
      expect(find.text('Unlock Honey glow?'), findsOneWidget);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
    },
  );
}

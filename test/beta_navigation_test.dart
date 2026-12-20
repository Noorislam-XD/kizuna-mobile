import 'package:kizuna/features/auth/domain/models/user.dart';
import 'package:kizuna/features/recommendations/data/kizuna_recommendation_repository.dart';
import 'package:kizuna/features/recommendations/domain/models/kizuna_recommendation.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kizuna/app.dart';
import 'package:kizuna/core/theme/theme_provider.dart';
import 'package:kizuna/core/api/pagination.dart';
import 'package:kizuna/features/auth/presentation/controllers/auth_controller.dart';
import 'package:kizuna/features/notifications/data/notification_repository.dart';
import 'package:kizuna/features/hub/play.dart';
import 'package:kizuna/features/anime/data/anime_repository.dart';
import 'package:kizuna/features/anime/domain/models/anime.dart';
import 'package:kizuna/features/manga/data/manga_repository.dart';
import 'package:kizuna/features/manga/domain/models/manga.dart';
import 'package:kizuna/features/tracking/data/tracking_repository.dart';
import 'package:kizuna/features/tracking/domain/models/tracking_entry.dart';
import 'package:kizuna/features/profile/data/profile_repository.dart';
import 'package:kizuna/features/feed/data/feed_repository.dart';
import 'package:kizuna/features/feed/domain/models/discover_feed.dart';
import 'package:kizuna/features/feed/domain/models/post.dart';
import 'play_test.dart' show TestUser, day;

class _Member extends AuthController {
  @override
  Future<User> build() async => const User(
    id: 'local',
    username: 'Sample',
    isPremium: true,
    isVerified: true,
    tier: 'plus',
  );
}

class _Ni extends Fake implements KizunaRecommendationRepository {
  @override
  Future<List<KizunaRecommendation>> personalized({
    required String mediaType,
    int limit = 12,
  }) async => [
    KizunaRecommendation(
      title: 'Member $mediaType',
      type: mediaType,
      mediaType: mediaType,
      reason: 'Sample reason',
      matchScore: 92,
    ),
  ];
}

class _Feed extends Fake implements FeedRepository {
  int calls = 0;
  final pending = Completer<JikanDiscoverFeed>();
  @override
  Future<CursorPage<Post>> home({int limit = 20, String? before}) async =>
      const CursorPage(items: []);
  @override
  Future<CursorPage<Post>> discover({int limit = 20, String? before}) async =>
      const CursorPage(items: []);
  @override
  Future<JikanDiscoverFeed> jikanDiscover({
    int limit = 10,
    int page = 1,
  }) async {
    calls++;
    if (calls == 2) return pending.future;
    return JikanDiscoverFeed(
      source: 'KIZUNA',
      page: page,
      hasNext: page == 1,
      sections: [
        JikanDiscoverSection(
          title: 'Explore anime',
          items: [
            JikanDiscoverItem(
              kind: 'anime',
              malId: page,
              title: 'Series $page',
            ),
          ],
        ),
      ],
    );
  }
}

class _Anime extends Fake implements AnimeRepository {
  @override
  Future<AnimeSearchPage> myRecommendations({int perPage = 20}) async =>
      const AnimeSearchPage(
        items: [AnimeSummary(anilistId: 2, titleEnglish: 'Sample anime')],
        page: 1,
        perPage: 20,
        hasNext: false,
      );
}

class _Manga extends Fake implements MangaRepository {
  @override
  Future<MangaSearchPage> myRecommendations({int perPage = 20}) async =>
      const MangaSearchPage(
        items: [MangaSummary(anilistId: 3, titleEnglish: 'Sample manga')],
        page: 1,
        perPage: 20,
        hasNext: false,
      );
}

Future<_Feed> _start(WidgetTester t, {bool plus = false}) async {
  t.view.physicalSize = const Size(360, 760);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final feed = _Feed();
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(plus ? _Member.new : TestUser.new),
        kizunaRecommendationRepositoryProvider.overrideWithValue(_Ni()),
        sharedPreferencesProvider.overrideWithValue(prefs),
        unreadCountProvider.overrideWith((_) async => 0),
        myStatsProvider.overrideWith(
          (_) async => const ProfileStats(
            watching: 1,
            completed: 1,
            planning: 0,
            paused: 0,
            dropped: 0,
            totalEpisodesWatched: 12,
            followerCount: 0,
            followingCount: 0,
            achievementCount: 0,
          ),
        ),
        trendingAnimeProvider.overrideWith((_) async => []),
        trendingMangaProvider.overrideWith((_) async => []),
        trackingListProvider(
          TrackingStatus.watching,
        ).overrideWith((_) async => []),
        playProvider.overrideWith((_) async => day),
        feedRepositoryProvider.overrideWithValue(feed),
        animeRepositoryProvider.overrideWithValue(_Anime()),
        mangaRepositoryProvider.overrideWithValue(_Manga()),
      ],
      child: const KizunaApp(),
    ),
  );
  await t.pumpAndSettle();
  return feed;
}

Future<void> tap(WidgetTester t, String text) async {
  final f = find.text(text);
  if (f.hitTestable().evaluate().isEmpty) {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
  }
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('Plus routes to Kizuna Ni for both formats', (t) async {
    await _start(t, plus: true);
    await tap(t, 'For You');
    expect(find.text('Kizuna Ni · Plus'), findsOneWidget);
    expect(find.text('Member anime'), findsOneWidget);
    await tap(t, 'Manga');
    expect(find.text('Member manga'), findsOneWidget);
  });
  testWidgets(
    'Discover only spins during a request and retries the next page',
    (t) async {
      final feed = await _start(t);
      await tap(t, 'Social');
      await tap(t, 'Discover');
      expect(find.text('Series 1'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await t.tap(find.text('Load more anime'));
      await t.pump();
      expect(find.text('Loading titles…'), findsOneWidget);
      feed.pending.completeError(StateError('temporary'));
      await t.pumpAndSettle();
      expect(find.text('Series 1'), findsOneWidget);
      await tap(t, 'Retry loading titles');
      expect(find.text('Series 2'), findsOneWidget);
      expect(feed.calls, 3);
      expect(find.text('Load more anime'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    },
  );
  testWidgets(
    'Avatar clears the banner, all stats fit and Plus has no checkout',
    (t) async {
      await _start(t);
      await tap(t, 'Profile');
      final avatar = t.getRect(find.byType(CircleAvatar).first);
      final banner = t.getRect(find.byType(FlexibleSpaceBar));
      expect(avatar.top, greaterThanOrEqualTo(banner.bottom));
      expect(t.getRect(find.text('Posts')).right, lessThanOrEqualTo(360));
      expect(find.byIcon(Icons.more_vert), findsNothing);
      expect(find.text('Delete Account'), findsNothing);
      await tap(t, 'Kizuna Plus');
      expect(find.text('Free beta'), findsOneWidget);
      expect(find.text('Subscribe'), findsNothing);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await tap(t, 'Account settings');
      expect(find.text('Delete Account'), findsOneWidget);
    },
  );
  testWidgets(
    'For You has two free tabs, child routes pop and only two root backs exit',
    (t) async {
      await _start(t);
      var exits = 0;
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemNavigator.pop') exits++;
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tap(t, 'For You');
      expect(find.text('Sample anime'), findsOneWidget);
      await tap(t, 'Manga');
      expect(find.text('Sample manga'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);
      expect(exits, 0);
      await t.binding.handlePopRoute();
      await t.pump(const Duration(milliseconds: 250));
      expect(find.text('Press Back again to exit Kizuna'), findsOneWidget);
      expect(exits, 0);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(exits, 1);
    },
  );
}

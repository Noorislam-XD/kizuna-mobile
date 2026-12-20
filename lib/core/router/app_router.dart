import 'exit_guard.dart';
import '../config/env.dart';
import '../../features/hub/guest.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/achievements/presentation/pages/achievements_page.dart';
import '../../features/activity/presentation/pages/activity_page.dart';
import '../../features/notifications/data/notification_repository.dart';
import '../../features/notifications/presentation/pages/notifications_page.dart';
import '../../features/anime/presentation/pages/anime_detail_page.dart';
import '../../features/anime/presentation/pages/anime_search_page.dart';
import '../../features/anime/domain/models/anime.dart' hide AnimeSearchPage;
import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../../features/auth/presentation/pages/change_password_page.dart';
import '../../features/auth/presentation/pages/forgot_password_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/pages/verify_email_page.dart';
import '../../features/auth/presentation/pages/reset_password_page.dart';
import '../../features/anime/presentation/pages/anime_list_page.dart';
import '../../features/anime/presentation/pages/ai_recommendations_page.dart';
import '../../features/tracking/domain/models/tracking_entry.dart';
import '../../features/feed/presentation/pages/post_detail_page.dart';
import '../../features/feed/presentation/pages/user_posts_page.dart';
import '../../features/feed/presentation/pages/post_search_page.dart';
import '../../features/collections/presentation/pages/collection_detail_page.dart';
import '../../features/collections/presentation/pages/collections_page.dart';
import '../../features/feed/presentation/pages/feed_page.dart';
import '../../features/hub/home.dart';
import '../../features/hub/play.dart';
import '../../features/profile/presentation/pages/followers_page.dart';
import '../../features/profile/presentation/pages/profile_page.dart';
import '../../features/profile/presentation/pages/public_profile_page.dart';
import '../../features/profile/presentation/pages/user_search_page.dart';
import '../../features/tracking/presentation/pages/tracking_page.dart';
import '../../features/profile/presentation/pages/showcase_editor_page.dart';
import '../../features/feed/presentation/pages/anime_posts_page.dart';
import '../../features/feed/presentation/pages/bookmarks_page.dart';
import '../../features/manga/presentation/pages/manga_detail_page.dart';
import '../../features/manga/presentation/pages/manga_search_page.dart';
import '../../features/tracking/presentation/pages/user_tracking_page.dart';
import '../../features/feed/presentation/pages/create_post_page.dart';
import '../../features/onboarding/presentation/pages/onboarding_page.dart';
import '../../features/profile/presentation/pages/advanced_stats_page.dart';
import '../../features/subscription/presentation/pages/paywall_page.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/feed',
    refreshListenable: GoRouterRefreshNotifier(ref),
    redirect: (context, state) {
      final authState = ref.read(authControllerProvider);
      final user = authState.asData?.value;
      final loggedIn = user != null;
      if (loggedIn &&
          !user.isVerified &&
          state.matchedLocation != '/reset-password') {
        return state.matchedLocation == '/verify-email'
            ? null
            : '/verify-email';
      }
      if (loggedIn && state.matchedLocation == '/verify-email') return '/feed';
      if (Env.inviteOnly && state.matchedLocation == '/register') {
        return '/login';
      }
      if (state.matchedLocation == '/guest') return loggedIn ? '/feed' : null;
      final goingToAuth =
          state.matchedLocation == '/login' ||
          state.matchedLocation == '/register' ||
          state.matchedLocation == '/forgot-password' ||
          state.matchedLocation == '/reset-password';
      if (!loggedIn && !goingToAuth) return '/login';
      if (loggedIn &&
          (state.matchedLocation == '/login' ||
              state.matchedLocation == '/register')) {
        return '/feed';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/guest', builder: (_, __) => const GuestLibrary()),
      GoRoute(
        path: '/login',
        builder: (_, __) => const ExitGuard(child: LoginPage()),
      ),
      GoRoute(
        path: '/verify-email',
        builder: (_, __) => const ExitGuard(child: VerifyEmailPage()),
      ),
      GoRoute(path: '/register', builder: (_, __) => const RegisterPage()),
      GoRoute(path: '/onboarding', builder: (_, __) => const OnboardingPage()),
      GoRoute(
        path: '/forgot-password',
        builder: (_, __) => const ForgotPasswordPage(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (_, state) =>
            ResetPasswordPage(token: state.uri.queryParameters['token'] ?? ''),
      ),

      // Full-screen routes that live outside the shell (no bottom nav)
      GoRoute(
        path: '/anime/:id',
        builder: (_, state) =>
            AnimeDetailPage(anilistId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/manga/:id',
        builder: (_, state) =>
            MangaDetailPage(anilistId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/user/:username',
        builder: (_, state) =>
            PublicProfilePage(username: state.pathParameters['username']!),
      ),
      GoRoute(
        path: '/collections/:id',
        builder: (_, state) =>
            CollectionDetailPage(collectionId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/notifications',
        builder: (_, __) => const NotificationsPage(),
      ),
      GoRoute(
        path: '/settings/password',
        builder: (_, __) => const ChangePasswordPage(),
      ),
      // Specific post sub-routes MUST come before /posts/:id
      GoRoute(
        path: '/posts/search',
        builder: (_, __) => const PostSearchPage(),
      ),
      GoRoute(
        path: '/posts/by-anime/:id',
        builder: (_, state) =>
            AnimePostsPage(anilistId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/posts/create',
        builder: (_, state) => CreatePostPage(
          prefilledAnimeId: int.tryParse(
            state.uri.queryParameters['animeId'] ?? '',
          ),
          prefilledAnime: state.extra as AnimeSummary?,
        ),
      ),
      GoRoute(
        path: '/posts/:id',
        builder: (_, state) =>
            PostDetailPage(postId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/user/:username/followers',
        builder: (_, state) => FollowersPage(
          username: state.pathParameters['username']!,
          initialTab:
              int.tryParse(state.uri.queryParameters['tab'] ?? '0') ?? 0,
        ),
      ),
      GoRoute(
        path: '/recommendations',
        builder: (_, __) => const AiRecommendationsPage(),
      ),
      GoRoute(
        path: '/user/:username/posts',
        builder: (_, state) =>
            UserPostsPage(username: state.pathParameters['username']!),
      ),
      GoRoute(
        path: '/profile/showcase',
        builder: (_, __) => const ShowcaseEditorPage(),
      ),
      GoRoute(path: '/bookmarks', builder: (_, __) => const BookmarksPage()),
      GoRoute(
        path: '/user/:username/tracking',
        builder: (_, state) =>
            UserTrackingPage(username: state.pathParameters['username']!),
      ),
      GoRoute(path: '/paywall', builder: (_, __) => const PaywallPage()),
      GoRoute(
        path: '/anime-list/:status',
        builder: (_, state) {
          final s = TrackingStatus.values.firstWhere(
            (e) => e.apiValue == state.pathParameters['status'],
            orElse: () => TrackingStatus.watching,
          );
          return AnimeListPage(status: s);
        },
      ),
      GoRoute(path: '/users', builder: (_, __) => const UserSearchPage()),

      ShellRoute(
        builder: (context, state, child) => ExitGuard(
          key: ValueKey(state.uri.path),
          child: HomeShell(child: child),
        ),
        routes: [
          GoRoute(path: '/feed', builder: (_, __) => const HomePage()),
          GoRoute(path: '/community', builder: (_, __) => const FeedPage()),
          GoRoute(path: '/play', builder: (_, __) => const PlayPage()),
          GoRoute(path: '/search', builder: (_, __) => const AnimeSearchPage()),
          GoRoute(path: '/manga', builder: (_, __) => const MangaSearchPage()),
          GoRoute(
            path: '/ai',
            builder: (_, __) => const AiRecommendationsPage(),
          ),
          GoRoute(path: '/tracking', builder: (_, __) => const TrackingPage()),
          GoRoute(
            path: '/collections',
            builder: (_, __) => const CollectionsPage(),
          ),
          GoRoute(
            path: '/profile',
            builder: (_, __) => const ProfilePage(),
            routes: [
              GoRoute(
                path: 'achievements',
                builder: (_, __) => const AchievementsPage(),
              ),
              GoRoute(
                path: 'activity',
                builder: (_, __) => const ActivityPage(),
              ),
              GoRoute(
                path: 'advanced-stats',
                builder: (_, __) => const AdvancedStatsPage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

class GoRouterRefreshNotifier extends ChangeNotifier {
  GoRouterRefreshNotifier(Ref ref) {
    ref.listen(authControllerProvider, (_, __) => notifyListeners());
  }
}

class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.child});

  final Widget child;

  static const _routes = [
    '/feed',
    '/community',
    '/play',
    '/tracking',
    '/profile',
  ];
  int _indexFor(BuildContext context) {
    final loc = GoRouterState.of(context).matchedLocation;
    if (loc == '/collections') return 3;
    final i = _routes.indexWhere((r) => loc.startsWith(r));
    return i < 0 ? 0 : i;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final idx = _indexFor(context);
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: idx,
        onDestinationSelected: (i) => context.go(_routes[i]),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          const NavigationDestination(
            icon: Icon(Icons.forum_outlined),
            selectedIcon: Icon(Icons.forum_rounded),
            label: 'Social',
          ),
          const NavigationDestination(
            icon: Icon(Icons.sports_esports_outlined),
            selectedIcon: Icon(Icons.sports_esports),
            label: 'Play',
          ),
          const NavigationDestination(
            icon: Icon(Icons.bookmarks_outlined),
            selectedIcon: Icon(Icons.bookmarks),
            label: 'Library',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.person_outline),
            ),
            selectedIcon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.person),
            ),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

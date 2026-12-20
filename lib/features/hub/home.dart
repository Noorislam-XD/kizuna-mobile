import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../anime/data/anime_repository.dart';
import '../manga/data/manga_repository.dart';
import '../feed/presentation/widgets/now_watching_banner.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import 'play.dart';

class Panorama extends StatelessWidget {
  const Panorama({
    super.key,
    required this.child,
    this.asset = 'harbor',
    this.height = 216,
  });
  final Widget child;
  final String asset;
  final double height;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/art/$asset.png',
            fit: BoxFit.cover,
            alignment: const Alignment(.42, 0),
            cacheWidth: 1080,
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomLeft,
                end: Alignment.topRight,
                colors: [
                  Color(0xf2090b21),
                  Color(0x88090b21),
                  Color(0x00090b21),
                ],
                stops: [0, .43, .8],
              ),
            ),
          ),
        ),
        Container(
          constraints: BoxConstraints(minHeight: height),
          alignment: Alignment.bottomLeft,
          padding: const EdgeInsets.all(20),
          child: DefaultTextStyle(
            style: Theme.of(
              context,
            ).textTheme.bodyMedium!.copyWith(color: Colors.white),
            child: child,
          ),
        ),
      ],
    ),
  );
}

class HomePage extends ConsumerWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final anime = ref.watch(trendingAnimeProvider);
    final manga = ref.watch(trendingMangaProvider);
    final player =
        ref.watch(playOverrideProvider) ?? ref.watch(playProvider).valueOrNull;
    final user = ref.watch(authControllerProvider).asData?.value;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.auto_awesome_rounded, color: cs.primary),
            const SizedBox(width: 9),
            const Text(
              'KIZUNA',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: 3,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => context.push('/notifications'),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          IconButton(
            tooltip: 'Find friends',
            onPressed: () => context.push('/users'),
            icon: const Icon(Icons.person_search_outlined),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(playOverrideProvider);
          ref.invalidate(playProvider);
          ref.invalidate(trendingAnimeProvider);
          ref.invalidate(trendingMangaProvider);
          await Future.wait([
            ref.read(trendingAnimeProvider.future),
            ref.read(trendingMangaProvider.future),
          ]).then<void>((_) {}, onError: (_, __) {});
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: Panorama(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      player == null
                          ? 'KIZUNA   /   DAILY'
                          : 'LEVEL  ${player['level']}     ·     ${player['streak']} DAY STREAK',
                      style: const TextStyle(
                        fontSize: 11,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xffffdfb4),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      'Hi, ${user?.displayName ?? user?.username ?? 'there'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 28,
                        letterSpacing: -1,
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xff211937),
                      ),
                      onPressed: () => context.go('/play'),
                      icon: const Icon(Icons.bolt_rounded, size: 18),
                      label: const Text('Daily challenge'),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  for (final link in [
                    (Icons.tv_rounded, 'Anime', '/search'),
                    (Icons.menu_book_rounded, 'Manga', '/manga'),
                    (Icons.bookmarks_outlined, 'Lists', '/collections'),
                  ])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            minimumSize: const Size(0, 48),
                          ),
                          onPressed: () => context.push(link.$3),
                          icon: Icon(link.$1, size: 17),
                          label: Text(
                            link.$2,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Material(
                color: cs.secondaryContainer,
                borderRadius: BorderRadius.circular(20),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: Icon(
                    Icons.auto_awesome_rounded,
                    color: cs.onSecondaryContainer,
                  ),
                  title: const Text(
                    'For You',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: const Text('Anime and manga recommendations'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/recommendations'),
                ),
              ),
            ),
            const NowWatchingBanner(),
            _shelf(
              context,
              'Explore anime',
              '/search',
              anime.when(
                data: (rows) => _rail(context, [
                  for (final r in rows)
                    (r.displayTitle, r.coverImageUrl, '/anime/${r.anilistId}'),
                ]),
                loading: _loading,
                error: (_, __) =>
                    _retry(() => ref.invalidate(trendingAnimeProvider)),
              ),
            ),
            _shelf(
              context,
              'Manga shelf',
              '/manga',
              manga.when(
                data: (rows) => _rail(context, [
                  for (final r in rows)
                    (r.displayTitle, r.coverImageUrl, '/manga/${r.anilistId}'),
                ]),
                loading: _loading,
                error: (_, __) =>
                    _retry(() => ref.invalidate(trendingMangaProvider)),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Original Kizuna title cards  ·  Catalogue facts from Wikidata',
                style: TextStyle(fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _loading() => const Center(child: CircularProgressIndicator());
  Widget _retry(VoidCallback f) => Center(
    child: TextButton.icon(
      onPressed: f,
      icon: const Icon(Icons.refresh),
      label: const Text('Reload shelf'),
    ),
  );
  Widget _shelf(BuildContext c, String name, String route, Widget child) =>
      Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(19, 12, 8, 3),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: Theme.of(c).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.6,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => c.go(route),
                  label: const Text('See all'),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                ),
              ],
            ),
          ),
          SizedBox(height: 204, child: child),
        ],
      );
  Widget _rail(BuildContext context, List<(String, String?, String)> items) =>
      ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (c, i) {
          final item = items[i];
          return TweenAnimationBuilder<double>(
            duration: Duration(milliseconds: 220 + (i % 4) * 60),
            tween: Tween(begin: 0, end: 1),
            builder: (_, value, child) => Opacity(
              opacity: value,
              child: Transform.translate(
                offset: Offset(0, 12 * (1 - value)),
                child: child,
              ),
            ),
            child: Semantics(
              label: item.$1,
              button: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => context.push(item.$3),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    width: 132,
                    height: 198,
                    child: ColoredBox(
                      color: Theme.of(c).colorScheme.surfaceContainerHighest,
                      child: CachedNetworkImage(
                        imageUrl: item.$2 ?? '',
                        fit: BoxFit.cover,
                        memCacheWidth: 360,
                        placeholder: (_, __) => Center(
                          child: Text(item.$1, textAlign: TextAlign.center),
                        ),
                        errorWidget: (_, __, ___) => Center(
                          child: Text(item.$1, textAlign: TextAlign.center),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
}

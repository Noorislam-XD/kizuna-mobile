import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/anime_repository.dart';
import '../../domain/models/anime.dart';

final _queryProvider = StateProvider.autoDispose<String>((_) => '');
final _genreProvider = StateProvider.autoDispose<String?>((_) => null);
final _tagProvider = StateProvider.autoDispose<String?>((_) => null);
final _formatProvider = StateProvider.autoDispose<String?>((_) => null);
final _seasonYearProvider = StateProvider.autoDispose<int?>((_) => null);
final _seasonProvider = StateProvider.autoDispose<String?>((_) => null);
final _airingOnlyProvider = StateProvider.autoDispose<bool>((_) => false);
final _gridViewProvider = StateProvider<bool>((_) => true);

const _formats = ['TV'];
const _seasonYears = [2026, 2025, 2024, 2023, 2022, 2021, 2020, 2019, 2018];

const _popularGenres = [
  'Action',
  'Adventure',
  'Comedy',
  'Drama',
  'Fantasy',
  'Horror',
  'Mystery',
  'Romance',
  'Sci-Fi',
  'Slice of Life',
  'Sports',
  'Supernatural',
  'Thriller',
];

const _subGenres = [
  'Isekai',
  'School',
  'Shounen',
  'Shoujo',
  'Seinen',
  'Josei',
  'Magic',
  'Demons',
  'Vampire',
  'Martial Arts',
  'Super Power',
  'Military',
  'Space',
  'Survival',
  'Time Manipulation',
  'Video Games',
  'Idol',
  'Iyashikei',
  'Female Harem',
];

const _subGenreLabels = {
  'Female Harem': 'Harem',
};

class AnimeSearchPage extends ConsumerStatefulWidget {
  const AnimeSearchPage({super.key});

  @override
  ConsumerState<AnimeSearchPage> createState() => _AnimeSearchPageState();
}

class _AnimeSearchPageState extends ConsumerState<AnimeSearchPage> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _debounce;
  bool _didInit = false;
  final List<AnimeSummary> _items = [];
  String _activeSearchKey = '';
  int _page = 1;
  bool _hasNext = false;
  bool _isLoading = false;
  Object? _error;

  static const _pageSize = 30;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInit) return;
    _didInit = true;
    final uri = GoRouterState.of(context).uri;
    final genre = uri.queryParameters['genre'];
    if (genre != null && genre.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(_genreProvider.notifier).state = genre;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scrollController.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _isLoading || !_hasNext) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 500) {
      unawaited(_loadNextPage());
    }
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      ref.read(_queryProvider.notifier).state = value;
    });
  }

  void _clearFilters() {
    ref.read(_genreProvider.notifier).state = null;
    ref.read(_tagProvider.notifier).state = null;
    ref.read(_formatProvider.notifier).state = null;
    ref.read(_seasonYearProvider.notifier).state = null;
    ref.read(_seasonProvider.notifier).state = null;
    ref.read(_airingOnlyProvider.notifier).state = false;
  }

  String _searchKey({
    required String query,
    required String? genre,
    required String? tag,
    required String? format,
    required int? seasonYear,
    required String? season,
    required bool airingOnly,
  }) {
    return [
      query.trim(),
      genre ?? '',
      tag ?? '',
      format ?? '',
      seasonYear?.toString() ?? '',
      season ?? '',
      airingOnly ? 'airing' : '',
    ].join('|');
  }

  void _syncSearch(String key, bool hasFilter) {
    if (!hasFilter) {
      if (_activeSearchKey.isEmpty && _items.isEmpty) return;
      _activeSearchKey = '';
      _items.clear();
      _page = 1;
      _hasNext = false;
      _isLoading = false;
      _error = null;
      return;
    }
    if (key == _activeSearchKey) return;
    _activeSearchKey = key;
    _items.clear();
    _page = 1;
    _hasNext = false;
    _error = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_loadNextPage(reset: true));
    });
  }

  Future<void> _loadNextPage({bool reset = false}) async {
    if (_isLoading) return;
    final query = ref.read(_queryProvider).trim();
    final genre = ref.read(_genreProvider);
    final tag = ref.read(_tagProvider);
    final format = ref.read(_formatProvider);
    final seasonYear = ref.read(_seasonYearProvider);
    final season = ref.read(_seasonProvider);
    final airingOnly = ref.read(_airingOnlyProvider);
    final hasFilter = query.length >= 2 ||
        genre != null ||
        tag != null ||
        format != null ||
        seasonYear != null ||
        season != null ||
        airingOnly;
    if (!hasFilter) return;

    setState(() {
      _isLoading = true;
      _error = null;
      if (reset) {
        _items.clear();
        _page = 1;
        _hasNext = false;
      }
    });

    try {
      final page = await ref.read(animeRepositoryProvider).search(
            query,
            page: _page,
            perPage: _pageSize,
            genre: genre,
            tag: tag,
            format: format,
            seasonYear: seasonYear,
            season: season,
            status: airingOnly ? 'RELEASING' : null,
          );
      if (!mounted) return;
      setState(() {
        _items.addAll(page.items);
        _hasNext = page.hasNext;
        _page += 1;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _openFilters() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FilterSheet(
        genre: ref.watch(_genreProvider),
        tag: ref.watch(_tagProvider),
        format: ref.watch(_formatProvider),
        seasonYear: ref.watch(_seasonYearProvider),
        season: ref.watch(_seasonProvider),
        airingOnly: ref.watch(_airingOnlyProvider),
        onGenre: (value) => ref.read(_genreProvider.notifier).state = value,
        onTag: (value) => ref.read(_tagProvider.notifier).state = value,
        onFormat: (value) => ref.read(_formatProvider.notifier).state = value,
        onSeasonYear: (value) =>
            ref.read(_seasonYearProvider.notifier).state = value,
        onSeason: (value) => ref.read(_seasonProvider.notifier).state = value,
        onAiringOnly: (value) =>
            ref.read(_airingOnlyProvider.notifier).state = value,
        onClear: _clearFilters,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(_queryProvider);
    final genre = ref.watch(_genreProvider);
    final tag = ref.watch(_tagProvider);
    final format = ref.watch(_formatProvider);
    final seasonYear = ref.watch(_seasonYearProvider);
    final season = ref.watch(_seasonProvider);
    final airingOnly = ref.watch(_airingOnlyProvider);
    final gridView = ref.watch(_gridViewProvider);
    final filterCount = [
      genre,
      tag,
      format,
      seasonYear,
      season,
      if (airingOnly) true,
    ].where((value) => value != null).length;
    final hasFilter = query.trim().length >= 2 || filterCount > 0;
    final searchKey = _searchKey(
      query: query,
      genre: genre,
      tag: tag,
      format: format,
      seasonYear: seasonYear,
      season: season,
      airingOnly: airingOnly,
    );
    _syncSearch(searchKey, hasFilter);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: TextField(
          controller: _controller,
          onChanged: _onChanged,
          decoration: const InputDecoration(
            hintText: 'Search anime...',
            border: InputBorder.none,
            isDense: true,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Filters',
            icon: Badge.count(
              count: filterCount,
              isLabelVisible: filterCount > 0,
              child: const Icon(Icons.tune),
            ),
            onPressed: _openFilters,
          ),
          IconButton(
            tooltip: gridView ? 'List view' : 'Grid view',
            icon: Icon(gridView ? Icons.view_list : Icons.grid_view),
            onPressed: () =>
                ref.read(_gridViewProvider.notifier).state = !gridView,
          ),
        ],
      ),
      body: Column(
        children: [
          _ActiveFiltersBar(
            genre: genre,
            tag: tag,
            format: format,
            seasonYear: seasonYear,
            season: season,
            airingOnly: airingOnly,
            onClearGenre: () => ref.read(_genreProvider.notifier).state = null,
            onClearTag: () => ref.read(_tagProvider.notifier).state = null,
            onClearFormat: () =>
                ref.read(_formatProvider.notifier).state = null,
            onClearSeasonYear: () =>
                ref.read(_seasonYearProvider.notifier).state = null,
            onClearSeason: () =>
                ref.read(_seasonProvider.notifier).state = null,
            onClearAiring: () =>
                ref.read(_airingOnlyProvider.notifier).state = false,
          ),
          Expanded(
            child: hasFilter
                ? _PagedAnimeResults(
                    items: _items,
                    gridView: gridView,
                    controller: _scrollController,
                    isLoading: _isLoading,
                    hasNext: _hasNext,
                    error: _error,
                    onRetry: () => unawaited(_loadNextPage()),
                  )
                : const _DiscoverySections(),
          ),
        ],
      ),
    );
  }
}

class _ActiveFiltersBar extends StatelessWidget {
  const _ActiveFiltersBar({
    required this.genre,
    required this.tag,
    required this.format,
    required this.seasonYear,
    required this.season,
    required this.airingOnly,
    required this.onClearGenre,
    required this.onClearTag,
    required this.onClearFormat,
    required this.onClearSeasonYear,
    required this.onClearSeason,
    required this.onClearAiring,
  });

  final String? genre;
  final String? tag;
  final String? format;
  final int? seasonYear;
  final String? season;
  final bool airingOnly;
  final VoidCallback onClearGenre;
  final VoidCallback onClearTag;
  final VoidCallback onClearFormat;
  final VoidCallback onClearSeasonYear;
  final VoidCallback onClearSeason;
  final VoidCallback onClearAiring;

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[
      if (tag != null)
        InputChip(
            label: Text('Sub: ${_subGenreLabel(tag!)}'), onDeleted: onClearTag),
      if (genre != null)
        InputChip(label: Text('Genre: $genre'), onDeleted: onClearGenre),
      if (format != null)
        InputChip(label: Text(format!), onDeleted: onClearFormat),
      if (seasonYear != null)
        InputChip(label: Text('$seasonYear'), onDeleted: onClearSeasonYear),
      if (season != null)
        InputChip(label: Text(_titleCase(season!)), onDeleted: onClearSeason),
      if (airingOnly)
        InputChip(label: const Text('Airing'), onDeleted: onClearAiring),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        itemCount: chips.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, index) => chips[index],
      ),
    );
  }
}

class _PagedAnimeResults extends StatelessWidget {
  const _PagedAnimeResults({
    required this.items,
    required this.gridView,
    required this.controller,
    required this.isLoading,
    required this.hasNext,
    required this.error,
    required this.onRetry,
  });

  final List<AnimeSummary> items;
  final bool gridView;
  final ScrollController controller;
  final bool isLoading;
  final bool hasNext;
  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty && isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (items.isEmpty && error != null) {
      return _ResultError(error: error!, onRetry: onRetry);
    }
    if (items.isEmpty) {
      return const Center(child: Text('No results.'));
    }

    final extraItemCount = (isLoading || error != null || hasNext) ? 1 : 0;
    if (gridView) {
      return GridView.builder(
        controller: controller,
        padding: const EdgeInsets.all(12),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 10,
          mainAxisSpacing: 12,
          childAspectRatio: 0.54,
        ),
        itemCount: items.length + extraItemCount,
        itemBuilder: (_, i) {
          if (i >= items.length) {
            return _ResultFooter(
              error: error,
              isLoading: isLoading,
              hasNext: hasNext,
              onRetry: onRetry,
            );
          }
          return _AnimeGridTile(anime: items[i]);
        },
      );
    }

    return ListView.separated(
      controller: controller,
      itemCount: items.length + extraItemCount,
      separatorBuilder: (_, i) => i >= items.length - 1
          ? const SizedBox.shrink()
          : const Divider(height: 1),
      itemBuilder: (_, i) {
        if (i >= items.length) {
          return _ResultFooter(
            error: error,
            isLoading: isLoading,
            hasNext: hasNext,
            onRetry: onRetry,
          );
        }
        return _AnimeRow(anime: items[i]);
      },
    );
  }
}

class _ResultFooter extends StatelessWidget {
  const _ResultFooter({
    required this.error,
    required this.isLoading,
    required this.hasNext,
    required this.onRetry,
  });

  final Object? error;
  final bool isLoading;
  final bool hasNext;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (error != null) {
      return Center(
        child: IconButton(
          tooltip: 'Retry',
          icon: const Icon(Icons.refresh),
          onPressed: onRetry,
        ),
      );
    }
    if (isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (hasNext) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

class _ResultError extends StatelessWidget {
  const _ResultError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              error.toString(),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterSheet extends StatelessWidget {
  const _FilterSheet({
    required this.genre,
    required this.tag,
    required this.format,
    required this.seasonYear,
    required this.season,
    required this.airingOnly,
    required this.onGenre,
    required this.onTag,
    required this.onFormat,
    required this.onSeasonYear,
    required this.onSeason,
    required this.onAiringOnly,
    required this.onClear,
  });

  final String? genre;
  final String? tag;
  final String? format;
  final int? seasonYear;
  final String? season;
  final bool airingOnly;
  final ValueChanged<String?> onGenre;
  final ValueChanged<String?> onTag;
  final ValueChanged<String?> onFormat;
  final ValueChanged<int?> onSeasonYear;
  final ValueChanged<String?> onSeason;
  final ValueChanged<bool> onAiringOnly;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.9,
        minChildSize: 0.45,
        maxChildSize: 0.96,
        builder: (context, controller) {
          return ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Row(
                children: [
                  Text('Filters',
                      style: Theme.of(context).textTheme.titleLarge),
                  const Spacer(),
                  TextButton(onPressed: onClear, child: const Text('Reset')),
                ],
              ),
              _FilterGroup<String>(
                title: 'Format',
                values: _formats,
                selected: format,
                labelFor: (value) => value,
                onSelected: onFormat,
              ),
              _FilterGroup<int>(
                title: 'Year',
                values: _seasonYears,
                selected: seasonYear,
                labelFor: (value) => '$value',
                onSelected: onSeasonYear,
              ),
              _FilterGroup<String>(
                title: 'Genre',
                values: _popularGenres,
                selected: genre,
                labelFor: (value) => value,
                onSelected: onGenre,
              ),
              _FilterGroup<String>(
                title: 'Sub Genre',
                values: _subGenres,
                selected: tag,
                labelFor: _subGenreLabel,
                onSelected: onTag,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FilterGroup<T> extends StatelessWidget {
  const _FilterGroup({
    required this.title,
    required this.values,
    required this.selected,
    required this.labelFor,
    required this.onSelected,
  });

  final String title;
  final List<T> values;
  final T? selected;
  final String Function(T value) labelFor;
  final ValueChanged<T?> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in values)
                FilterChip(
                  label: Text(labelFor(value)),
                  selected: value == selected,
                  onSelected: (_) =>
                      onSelected(value == selected ? null : value),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DiscoverySections extends ConsumerStatefulWidget {
  const _DiscoverySections();

  @override
  ConsumerState<_DiscoverySections> createState() => _DiscoverySectionsState();
}

class _DiscoverySectionsState extends ConsumerState<_DiscoverySections> {
  final _controller = ScrollController();
  final List<AnimeSummary> _trending = [];
  int _page = 1;
  bool _hasNext = false;
  bool _isLoading = false;
  Object? _error;

  static const _pageSize = 30;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_loadTrending(reset: true));
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_controller.hasClients || _isLoading || !_hasNext) return;
    final position = _controller.position;
    if (position.pixels >= position.maxScrollExtent - 500) {
      unawaited(_loadTrending());
    }
  }

  Future<void> _loadTrending({bool reset = false}) async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _error = null;
      if (reset) {
        _trending.clear();
        _page = 1;
        _hasNext = false;
      }
    });

    try {
      final page = await ref.read(animeRepositoryProvider).trendingPage(
            page: _page,
            perPage: _pageSize,
          );
      if (!mounted) return;
      setState(() {
        _trending.addAll(page.items);
        _hasNext = page.hasNext;
        _page += 1;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      controller: _controller,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Text('Explore anime',
                    style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                ActionChip(
                  avatar: const Icon(Icons.auto_awesome, size: 16),
                  label: const Text('For You'),
                  onPressed: () => context.push('/recommendations'),
                ),
              ],
            ),
          ),
        ),
        if (_trending.isEmpty && _isLoading)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_trending.isEmpty && _error != null)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _ResultError(
              error: _error!,
              onRetry: () => unawaited(_loadTrending()),
            ),
          )
        else if (_trending.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: Text('Search the KIZUNA catalog.')),
          )
        else ...[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 10,
                mainAxisSpacing: 12,
                childAspectRatio: 0.54,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) => _AnimeGridTile(anime: _trending[index]),
                childCount: _trending.length,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: _ResultFooter(
              error: _error,
              isLoading: _isLoading,
              hasNext: _hasNext,
              onRetry: () => unawaited(_loadTrending()),
            ),
          ),
        ],
      ],
    );
  }
}

class _AnimeGridTile extends StatelessWidget {
  const _AnimeGridTile({required this.anime});

  final AnimeSummary anime;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => context.push('/anime/${anime.anilistId}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: anime.coverImageUrl == null
                  ? const ColoredBox(
                      color: Color(0xFFE0E0E0),
                      child: Center(child: Icon(Icons.movie_outlined)),
                    )
                  : CachedNetworkImage(
                      imageUrl: anime.coverImageUrl!,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            anime.displayTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium,
          ),
          Text(
            [
              if (anime.format != null) anime.format,
              if (anime.seasonYear != null) '${anime.seasonYear}',
            ].whereType<String>().join(' - '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

class _AnimeRow extends StatelessWidget {
  const _AnimeRow({required this.anime});

  final AnimeSummary anime;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: anime.coverImageUrl == null
          ? const Icon(Icons.movie_outlined, size: 40)
          : ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: CachedNetworkImage(
                imageUrl: anime.coverImageUrl!,
                width: 44,
                height: 60,
                fit: BoxFit.cover,
              ),
            ),
      title: Text(anime.displayTitle,
          maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text([
        if (anime.format != null) anime.format,
        if (anime.episodes != null) '${anime.episodes} eps',
        if (anime.seasonYear != null) '${anime.seasonYear}',
      ].whereType<String>().join(' - ')),
      trailing: anime.averageScore == null
          ? null
          : Chip(label: Text((anime.averageScore! / 10).toStringAsFixed(1))),
      onTap: () => context.push('/anime/${anime.anilistId}'),
    );
  }
}

String _titleCase(String value) {
  final lower = value.toLowerCase();
  return '${lower[0].toUpperCase()}${lower.substring(1)}';
}

String _subGenreLabel(String value) => _subGenreLabels[value] ?? value;

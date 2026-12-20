import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/manga_repository.dart';
import '../../domain/models/manga.dart';

final _queryProvider = StateProvider.autoDispose<String>((_) => '');
final _genreProvider = StateProvider.autoDispose<String?>((_) => null);
final _tagProvider = StateProvider.autoDispose<String?>((_) => null);
final _formatProvider = StateProvider.autoDispose<String?>((_) => null);
final _yearProvider = StateProvider.autoDispose<int?>((_) => null);
final _statusProvider = StateProvider.autoDispose<String?>((_) => null);

const _formats = ['MANGA'];
const _years = [2026, 2025, 2024, 2023, 2022, 2021, 2020, 2019, 2018];
const _genres = [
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
const _tags = [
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
  'Survival',
  'Time Manipulation',
  'Video Games',
  'Harem',
  'Villainess',
  'Reincarnation',
  'Delinquents',
  'Work',
];

class MangaSearchPage extends ConsumerStatefulWidget {
  const MangaSearchPage({super.key});

  @override
  ConsumerState<MangaSearchPage> createState() => _MangaSearchPageState();
}

class _MangaSearchPageState extends ConsumerState<MangaSearchPage> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _debounce;
  final List<MangaSummary> _items = [];
  String _activeKey = '';
  int _page = 1;
  bool _hasNext = false;
  bool _isLoading = false;
  Object? _error;

  static const _pageSize = 30;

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

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      ref.read(_queryProvider.notifier).state = value;
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _isLoading || !_hasNext) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 500) {
      unawaited(_loadNextPage());
    }
  }

  void _clearFilters() {
    ref.read(_genreProvider.notifier).state = null;
    ref.read(_tagProvider.notifier).state = null;
    ref.read(_formatProvider.notifier).state = null;
    ref.read(_yearProvider.notifier).state = null;
    ref.read(_statusProvider.notifier).state = null;
  }

  String _key({
    required String query,
    required String? genre,
    required String? tag,
    required String? format,
    required int? year,
    required String? status,
  }) {
    return [
      query.trim(),
      genre ?? '',
      tag ?? '',
      format ?? '',
      year?.toString() ?? '',
      status ?? '',
    ].join('|');
  }

  void _syncSearch(String key, bool hasFilter) {
    if (!hasFilter) {
      if (_activeKey.isEmpty && _items.isEmpty) return;
      _activeKey = '';
      _items.clear();
      _page = 1;
      _hasNext = false;
      _isLoading = false;
      _error = null;
      return;
    }
    if (key == _activeKey) return;
    _activeKey = key;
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
    final year = ref.read(_yearProvider);
    final status = ref.read(_statusProvider);
    final hasFilter = query.length >= 2 ||
        genre != null ||
        tag != null ||
        format != null ||
        year != null ||
        status != null;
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
      final page = await ref.read(mangaRepositoryProvider).search(
            query,
            page: _page,
            perPage: _pageSize,
            genre: genre,
            tag: tag,
            format: format,
            startYear: year,
            status: status,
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
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openFilters() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _MangaFilterSheet(
        genre: ref.watch(_genreProvider),
        tag: ref.watch(_tagProvider),
        format: ref.watch(_formatProvider),
        year: ref.watch(_yearProvider),
        status: ref.watch(_statusProvider),
        onGenre: (value) => ref.read(_genreProvider.notifier).state = value,
        onTag: (value) => ref.read(_tagProvider.notifier).state = value,
        onFormat: (value) => ref.read(_formatProvider.notifier).state = value,
        onYear: (value) => ref.read(_yearProvider.notifier).state = value,
        onStatus: (value) => ref.read(_statusProvider.notifier).state = value,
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
    final year = ref.watch(_yearProvider);
    final status = ref.watch(_statusProvider);
    final filterCount = [
      genre,
      tag,
      format,
      year,
      status,
    ].where((value) => value != null).length;
    final hasFilter = query.trim().length >= 2 || filterCount > 0;
    final key = _key(
      query: query,
      genre: genre,
      tag: tag,
      format: format,
      year: year,
      status: status,
    );
    _syncSearch(key, hasFilter);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: TextField(
          controller: _controller,
          onChanged: _onChanged,
          decoration: const InputDecoration(
            hintText: 'Search manga...',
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
        ],
      ),
      body: Column(
        children: [
          _MangaActiveFiltersBar(
            genre: genre,
            tag: tag,
            format: format,
            year: year,
            status: status,
            onClearGenre: () => ref.read(_genreProvider.notifier).state = null,
            onClearTag: () => ref.read(_tagProvider.notifier).state = null,
            onClearFormat: () =>
                ref.read(_formatProvider.notifier).state = null,
            onClearYear: () => ref.read(_yearProvider.notifier).state = null,
            onClearStatus: () =>
                ref.read(_statusProvider.notifier).state = null,
          ),
          Expanded(
            child: hasFilter
                ? _MangaResults(
                    items: _items,
                    controller: _scrollController,
                    isLoading: _isLoading,
                    hasNext: _hasNext,
                    error: _error,
                    onRetry: () => unawaited(_loadNextPage()),
                  )
                : const _MangaDiscovery(),
          ),
        ],
      ),
    );
  }
}

class _MangaDiscovery extends ConsumerStatefulWidget {
  const _MangaDiscovery();

  @override
  ConsumerState<_MangaDiscovery> createState() => _MangaDiscoveryState();
}

class _MangaDiscoveryState extends ConsumerState<_MangaDiscovery> {
  final _controller = ScrollController();
  final List<MangaSummary> _items = [];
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
        _items.clear();
        _page = 1;
        _hasNext = false;
      }
    });
    try {
      final page = await ref.read(mangaRepositoryProvider).trendingPage(
            page: _page,
            perPage: _pageSize,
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
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty && _isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_items.isEmpty && _error != null) {
      return _MangaError(
        error: _error!,
        onRetry: () => unawaited(_loadTrending()),
      );
    }
    if (_items.isEmpty) {
      return const Center(child: Text('Search the KIZUNA manga catalog.'));
    }
    return CustomScrollView(
      controller: _controller,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Text(
              'Explore manga',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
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
              (context, index) => _MangaGridTile(manga: _items[index]),
              childCount: _items.length,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: _MangaFooter(
            error: _error,
            isLoading: _isLoading,
            hasNext: _hasNext,
            onRetry: () => unawaited(_loadTrending()),
          ),
        ),
      ],
    );
  }
}

class _MangaResults extends StatelessWidget {
  const _MangaResults({
    required this.items,
    required this.controller,
    required this.isLoading,
    required this.hasNext,
    required this.error,
    required this.onRetry,
  });

  final List<MangaSummary> items;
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
      return _MangaError(error: error!, onRetry: onRetry);
    }
    if (items.isEmpty) return const Center(child: Text('No results.'));

    final extraItemCount = (isLoading || error != null || hasNext) ? 1 : 0;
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
          return _MangaFooter(
            error: error,
            isLoading: isLoading,
            hasNext: hasNext,
            onRetry: onRetry,
          );
        }
        return _MangaGridTile(manga: items[i]);
      },
    );
  }
}

class _MangaGridTile extends StatelessWidget {
  const _MangaGridTile({required this.manga});

  final MangaSummary manga;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => context.push('/manga/${manga.anilistId}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: manga.coverImageUrl == null
                  ? const ColoredBox(
                      color: Color(0xFFE0E0E0),
                      child: Center(child: Icon(Icons.menu_book_outlined)),
                    )
                  : CachedNetworkImage(
                      imageUrl: manga.coverImageUrl!,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            manga.displayTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium,
          ),
          Text(
            [
              if (manga.format != null) manga.format,
              if (manga.startYear != null) '${manga.startYear}',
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

class _MangaFilterSheet extends StatelessWidget {
  const _MangaFilterSheet({
    required this.genre,
    required this.tag,
    required this.format,
    required this.year,
    required this.status,
    required this.onGenre,
    required this.onTag,
    required this.onFormat,
    required this.onYear,
    required this.onStatus,
    required this.onClear,
  });

  final String? genre;
  final String? tag;
  final String? format;
  final int? year;
  final String? status;
  final ValueChanged<String?> onGenre;
  final ValueChanged<String?> onTag;
  final ValueChanged<String?> onFormat;
  final ValueChanged<int?> onYear;
  final ValueChanged<String?> onStatus;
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
                  Text('Manga Filters',
                      style: Theme.of(context).textTheme.titleLarge),
                  const Spacer(),
                  TextButton(onPressed: onClear, child: const Text('Reset')),
                ],
              ),
              _MangaFilterGroup<String>(
                title: 'Format',
                values: _formats,
                selected: format,
                labelFor: _titleCase,
                onSelected: onFormat,
              ),
              _MangaFilterGroup<int>(
                title: 'Year',
                values: _years,
                selected: year,
                labelFor: (value) => '$value',
                onSelected: onYear,
              ),
              _MangaFilterGroup<String>(
                title: 'Sub Genre',
                values: _tags,
                selected: tag,
                labelFor: (value) => value,
                onSelected: onTag,
              ),
              _MangaFilterGroup<String>(
                title: 'Genre',
                values: _genres,
                selected: genre,
                labelFor: (value) => value,
                onSelected: onGenre,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MangaFilterGroup<T> extends StatelessWidget {
  const _MangaFilterGroup({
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

class _MangaActiveFiltersBar extends StatelessWidget {
  const _MangaActiveFiltersBar({
    required this.genre,
    required this.tag,
    required this.format,
    required this.year,
    required this.status,
    required this.onClearGenre,
    required this.onClearTag,
    required this.onClearFormat,
    required this.onClearYear,
    required this.onClearStatus,
  });

  final String? genre;
  final String? tag;
  final String? format;
  final int? year;
  final String? status;
  final VoidCallback onClearGenre;
  final VoidCallback onClearTag;
  final VoidCallback onClearFormat;
  final VoidCallback onClearYear;
  final VoidCallback onClearStatus;

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[
      if (tag != null)
        InputChip(label: Text('Sub: $tag'), onDeleted: onClearTag),
      if (genre != null)
        InputChip(label: Text('Genre: $genre'), onDeleted: onClearGenre),
      if (format != null)
        InputChip(label: Text(_titleCase(format!)), onDeleted: onClearFormat),
      if (year != null) InputChip(label: Text('$year'), onDeleted: onClearYear),
      if (status != null)
        InputChip(label: Text(_titleCase(status!)), onDeleted: onClearStatus),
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

class _MangaFooter extends StatelessWidget {
  const _MangaFooter({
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
    if (isLoading || hasNext) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CircularProgressIndicator(),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

class _MangaError extends StatelessWidget {
  const _MangaError({required this.error, required this.onRetry});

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
            Text(error.toString(), textAlign: TextAlign.center),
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

String _titleCase(String value) {
  final lower = value.toLowerCase().replaceAll('_', ' ');
  return lower
      .split(' ')
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}

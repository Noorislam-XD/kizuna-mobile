import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/models/anime.dart';

class AnimeRepository {
  AnimeRepository(this._client);

  final ApiClient _client;

  /// `GET /api/v1/anime/` → `AnimeSearchPage`.
  Future<AnimeSearchPage> search(
    String query, {
    int page = 1,
    int perPage = 20,
    String? genre,
    String? tag,
    String? format,
    int? seasonYear,
    String? season,
    String? status,
  }) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/anime/',
      query: {
        if (query.trim().isNotEmpty) 'query': query.trim(),
        if (genre != null) 'genre': genre,
        if (tag != null) 'tag': tag,
        if (format != null) 'format': format,
        if (seasonYear != null) 'season_year': seasonYear,
        if (season != null) 'season': season,
        if (status != null) 'status': status,
        'page': page,
        'per_page': perPage,
      },
    );
    return AnimeSearchPage.fromJson(res.data!);
  }

  /// `GET /api/v1/anime/{id}` → `AnimeDetail`.
  Future<AnimeDetail> detail(int anilistId) async {
    final res =
        await _client.get<Map<String, dynamic>>('/api/v1/anime/$anilistId');
    return AnimeDetail.fromJson(res.data!);
  }

  Future<AnimeSearchPage> trendingPage({
    int page = 1,
    int perPage = 20,
  }) async {
    final res = await _client.get<dynamic>(
      '/api/v1/anime/trending',
      query: {'page': page, 'per_page': perPage},
    );
    final data = res.data;
    if (data is Map<String, dynamic> && data.containsKey('items')) {
      return AnimeSearchPage.fromJson(data);
    }
    if (data is List) {
      final items = data
          .cast<Map<String, dynamic>>()
          .map(AnimeSummary.fromJson)
          .toList(growable: false);
      return AnimeSearchPage(
        items: items,
        page: page,
        perPage: perPage,
        hasNext: false,
      );
    }
    return AnimeSearchPage(
      items: const [],
      page: page,
      perPage: perPage,
      hasNext: false,
    );
  }

  /// `GET /api/v1/anime/trending` -> first page of trending anime.
  Future<List<AnimeSummary>> trending() async {
    return (await trendingPage()).items;
  }

  /// `GET /api/v1/anime/recommendations/me` → `AnimeSearchPage`.
  Future<AnimeSearchPage> myRecommendations({int perPage = 20}) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/anime/recommendations/me',
      query: {'per_page': perPage},
    );
    return AnimeSearchPage.fromJson(res.data!);
  }
}

final animeRepositoryProvider = Provider<AnimeRepository>((ref) {
  return AnimeRepository(ref.watch(apiClientProvider));
});

/// Trending anime — auto-refreshed when the widget subscribes.
final trendingAnimeProvider =
    FutureProvider.autoDispose<List<AnimeSummary>>((ref) {
  return ref.read(animeRepositoryProvider).trending();
});

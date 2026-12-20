import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/models/manga.dart';

class MangaRepository {
  MangaRepository(this._client);

  final ApiClient _client;

  Future<MangaSearchPage> search(
    String query, {
    int page = 1,
    int perPage = 30,
    String? genre,
    String? tag,
    String? format,
    int? startYear,
    String? status,
  }) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/manga/',
      query: {
        if (query.trim().isNotEmpty) 'query': query.trim(),
        if (genre != null) 'genre': genre,
        if (tag != null) 'tag': tag,
        if (format != null) 'format': format,
        if (startYear != null) 'start_year': startYear,
        if (status != null) 'status': status,
        'page': page,
        'per_page': perPage,
      },
    );
    return MangaSearchPage.fromJson(res.data!);
  }

  Future<MangaDetail> detail(int anilistId) async {
    final res =
        await _client.get<Map<String, dynamic>>('/api/v1/manga/$anilistId');
    return MangaDetail.fromJson(res.data!);
  }

  Future<MangaSearchPage> trendingPage({
    int page = 1,
    int perPage = 30,
  }) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/manga/trending',
      query: {'page': page, 'per_page': perPage},
    );
    return MangaSearchPage.fromJson(res.data!);
  }

  Future<List<MangaSummary>> trending({int perPage = 18}) async {
    return (await trendingPage(perPage: perPage)).items;
  }

  Future<MangaSearchPage> myRecommendations({int perPage = 20}) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/manga/recommendations/me',
      query: {'per_page': perPage},
    );
    return MangaSearchPage.fromJson(res.data!);
  }
}

final mangaRepositoryProvider = Provider<MangaRepository>((ref) {
  return MangaRepository(ref.watch(apiClientProvider));
});

final trendingMangaProvider =
    FutureProvider.autoDispose<List<MangaSummary>>((ref) {
  return ref.read(mangaRepositoryProvider).trending();
});

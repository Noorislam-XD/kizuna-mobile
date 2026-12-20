import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/models/kizuna_recommendation.dart';

class KizunaRecommendationRepository {
  KizunaRecommendationRepository(this._client);

  final ApiClient _client;

  Future<List<KizunaRecommendation>> personalized({
    required String mediaType,
    int limit = 12,
  }) async {
    final res = await _client.get<List<dynamic>>(
      '/api/v1/recommendations/me',
      query: {
        'media_type': mediaType,
        'limit': limit,
      },
    );
    final data = res.data ?? const [];
    return data
        .cast<Map<String, dynamic>>()
        .map(KizunaRecommendation.fromJson)
        .toList(growable: false);
  }
}

final kizunaRecommendationRepositoryProvider =
    Provider<KizunaRecommendationRepository>((ref) {
  return KizunaRecommendationRepository(ref.watch(apiClientProvider));
});

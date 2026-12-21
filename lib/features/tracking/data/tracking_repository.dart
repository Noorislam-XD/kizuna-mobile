import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/pagination.dart';
import '../domain/models/tracking_entry.dart';

class TrackingRepository {
  TrackingRepository(this._client);

  final ApiClient _client;

  /// `GET /api/v1/tracking/` returns `Page[TrackingEntryRead]`.
  Future<Page<TrackingEntry>> list({
    TrackingStatus? status,
    String mediaType = 'anime',
    int limit = 50,
    int offset = 0,
  }) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/tracking/',
      query: {
        if (status != null) 'status': status.apiValue,
        'media_type': mediaType,
        'limit': limit,
        'offset': offset,
      },
    );
    return Page.fromJson(res.data!, TrackingEntry.fromJson);
  }

  /// Create or upsert an entry. Backend field is `progress`, not
  /// `episodes_watched`.
  Future<TrackingEntry> upsert({
    required int anilistId,
    required TrackingStatus status,
    String mediaType = 'anime',
    int progress = 0,
    double? score,
    String? notes,
    DateTime? startedAt,
    DateTime? finishedAt,
  }) async {
    final res = await _client.post<Map<String, dynamic>>(
      '/api/v1/tracking/',
      data: {
        'anilist_id': anilistId,
        'media_type': mediaType,
        'status': status.apiValue,
        'progress': progress,
        if (score != null) 'score': score,
        if (notes != null) 'notes': notes,
        if (startedAt != null)
          'started_at': startedAt.toUtc().toIso8601String(),
        if (finishedAt != null)
          'finished_at': finishedAt.toUtc().toIso8601String(),
      },
    );
    return TrackingEntry.fromJson(res.data!);
  }

  Future<TrackingEntry> update(
    String entryId, {
    TrackingStatus? status,
    int? progress,
    double? score,
    String? notes,
    DateTime? startedAt,
    DateTime? finishedAt,
  }) async {
    final res = await _client.patch<Map<String, dynamic>>(
      '/api/v1/tracking/$entryId',
      data: {
        if (status != null) 'status': status.apiValue,
        if (progress != null) 'progress': progress,
        if (score != null) 'score': score,
        if (notes != null) 'notes': notes,
        if (startedAt != null)
          'started_at': startedAt.toUtc().toIso8601String(),
        if (finishedAt != null)
          'finished_at': finishedAt.toUtc().toIso8601String(),
      },
    );
    return TrackingEntry.fromJson(res.data!);
  }

  Future<void> delete(String entryId) async {
    await _client.delete<void>('/api/v1/tracking/$entryId');
  }

  /// `GET /api/v1/tracking/by-anilist/{anilistId}` → entry or null.
  Future<TrackingEntry?> byAnilistId(
    int anilistId, {
    String mediaType = 'anime',
  }) async {
    try {
      final res = await _client.get<Map<String, dynamic>?>(
        '/api/v1/tracking/by-anilist/$anilistId',
        query: {'media_type': mediaType},
      );
      if (res.data == null) return null;
      return TrackingEntry.fromJson(res.data!);
    } catch (_) {
      return null;
    }
  }

  /// `GET /api/v1/tracking/by-user/{username}` → public tracking list.
  Future<Page<TrackingEntry>> byUser(
    String username, {
    TrackingStatus? status,
    String mediaType = 'anime',
    int limit = 50,
    int offset = 0,
  }) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/tracking/by-user/$username',
      query: {
        if (status != null) 'status': status.apiValue,
        'media_type': mediaType,
        'limit': limit,
        'offset': offset,
      },
    );
    return Page.fromJson(res.data!, TrackingEntry.fromJson);
  }
}

final trackingRepositoryProvider = Provider<TrackingRepository>((ref) {
  return TrackingRepository(ref.watch(apiClientProvider));
});

final trackingListProvider = FutureProvider.autoDispose
    .family<List<TrackingEntry>, TrackingStatus?>((ref, status) async {
      final page = await ref
          .read(trackingRepositoryProvider)
          .list(status: status);
      return page.items;
    });

typedef MediaTrackingListKey = ({TrackingStatus? status, String mediaType});

final mediaTrackingListProvider = FutureProvider.autoDispose
    .family<List<TrackingEntry>, MediaTrackingListKey>((ref, key) async {
      final repo = ref.read(trackingRepositoryProvider);
      final entries = <TrackingEntry>[];
      while (true) {
        final page = await repo.list(
          status: key.status,
          mediaType: key.mediaType,
          limit: 100,
          offset: entries.length,
        );
        entries.addAll(page.items);
        if (!page.hasMore || page.items.isEmpty) break;
      }
      return entries;
    });

final trackingByAnilistProvider = FutureProvider.autoDispose
    .family<TrackingEntry?, int>((ref, anilistId) {
      return ref.read(trackingRepositoryProvider).byAnilistId(anilistId);
    });

final mangaTrackingByAnilistProvider = FutureProvider.autoDispose
    .family<TrackingEntry?, int>((ref, anilistId) {
      return ref
          .read(trackingRepositoryProvider)
          .byAnilistId(anilistId, mediaType: 'manga');
    });

/// Public watching list for a user (status=watching, limit 10).
final userWatchingProvider = FutureProvider.autoDispose
    .family<List<TrackingEntry>, String>((ref, username) async {
      final page = await ref
          .read(trackingRepositoryProvider)
          .byUser(username, status: TrackingStatus.watching, limit: 10);
      return page.items;
    });

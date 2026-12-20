import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/pagination.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../domain/models/collection.dart';

class CollectionRepository {
  CollectionRepository(this._client);

  final ApiClient _client;

  /// Backend exposes collections per-user at
  /// `GET /api/v1/collections/by-user/{username}` and returns `Page`.
  /// Owners see private + public, viewers see only public.
  Future<Page<Collection>> listForUser(
    String username, {
    String? mediaType,
    int limit = 20,
    int offset = 0,
  }) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/collections/by-user/$username',
      query: {
        'limit': limit,
        'offset': offset,
        if (mediaType != null) 'media_type': mediaType,
      },
    );
    return Page.fromJson(res.data!, Collection.fromJson);
  }

  Future<Collection> get(String id) async {
    final res =
        await _client.get<Map<String, dynamic>>('/api/v1/collections/$id');
    return Collection.fromJson(res.data!);
  }

  Future<Collection> create({
    required String title,
    String? description,
    String? coverImageUrl,
    bool isPublic = true,
    String mediaType = 'anime',
  }) async {
    final res = await _client.post<Map<String, dynamic>>(
      '/api/v1/collections/',
      data: {
        'title': title,
        if (description != null) 'description': description,
        if (coverImageUrl != null) 'cover_image_url': coverImageUrl,
        'is_public': isPublic,
        'media_type': mediaType,
      },
    );
    return Collection.fromJson(res.data!);
  }

  Future<Collection> update(
    String id, {
    String? title,
    String? description,
    String? coverImageUrl,
    bool? isPublic,
  }) async {
    final res = await _client.patch<Map<String, dynamic>>(
      '/api/v1/collections/$id',
      data: {
        if (title != null) 'title': title,
        if (description != null) 'description': description,
        if (coverImageUrl != null) 'cover_image_url': coverImageUrl,
        if (isPublic != null) 'is_public': isPublic,
      },
    );
    return Collection.fromJson(res.data!);
  }

  Future<CollectionItem> addItem(
    String collectionId,
    int anilistId, {
    String mediaType = 'anime',
    String? note,
    int? position,
  }) async {
    final res = await _client.post<Map<String, dynamic>>(
      '/api/v1/collections/$collectionId/items',
      data: {
        'anilist_id': anilistId,
        'media_type': mediaType,
        if (note != null) 'note': note,
        if (position != null) 'position': position,
      },
    );
    return CollectionItem.fromJson(res.data!);
  }

  Future<void> removeItem(String collectionId, String itemId) async {
    await _client.delete<void>(
      '/api/v1/collections/$collectionId/items/$itemId',
    );
  }

  Future<void> reorder(String collectionId, List<String> itemIds) async {
    await _client.post<void>(
      '/api/v1/collections/$collectionId/reorder',
      data: {'item_ids': itemIds},
    );
  }

  Future<void> delete(String collectionId) async {
    await _client.delete<void>('/api/v1/collections/$collectionId');
  }
}

final collectionRepositoryProvider = Provider<CollectionRepository>((ref) {
  return CollectionRepository(ref.watch(apiClientProvider));
});

/// Resolves the current user's username from auth state and lists their
/// collections.
final myCollectionsProvider = FutureProvider.autoDispose
    .family<List<Collection>, String>((ref, mediaType) async {
  final user = ref.watch(authControllerProvider).value;
  if (user == null) return const [];
  final page = await ref
      .read(collectionRepositoryProvider)
      .listForUser(user.username, mediaType: mediaType);
  return page.items;
});

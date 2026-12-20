import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/pagination.dart';
import '../domain/models/notification.dart';

class NotificationRepository {
  NotificationRepository(this._client);

  final ApiClient _client;

  Future<Page<AppNotification>> list({
    bool unreadOnly = false,
    int limit = 30,
    int offset = 0,
  }) async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/notifications/',
      query: {
        'unread_only': unreadOnly,
        'limit': limit,
        'offset': offset,
      },
    );
    return Page.fromJson(res.data!, AppNotification.fromJson);
  }

  Future<int> unreadCount() async {
    final res = await _client
        .get<Map<String, dynamic>>('/api/v1/notifications/unread-count');
    return (res.data!['count'] as num).toInt();
  }

  Future<AppNotification> markRead(String id) async {
    final res = await _client.patch<Map<String, dynamic>>(
      '/api/v1/notifications/$id/read',
    );
    return AppNotification.fromJson(res.data!);
  }

  Future<void> markAllRead() async {
    await _client.post<void>('/api/v1/notifications/read-all');
  }
}

final notificationRepositoryProvider =
    Provider<NotificationRepository>((ref) {
  return NotificationRepository(ref.watch(apiClientProvider));
});

final notificationsProvider =
    FutureProvider.autoDispose<List<AppNotification>>((ref) async {
  final page =
      await ref.read(notificationRepositoryProvider).list();
  return page.items;
});

final unreadCountProvider = FutureProvider.autoDispose<int>((ref) {
  return ref.read(notificationRepositoryProvider).unreadCount();
});

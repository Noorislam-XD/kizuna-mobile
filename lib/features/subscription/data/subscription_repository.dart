import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_client.dart';
import '../domain/models/subscription.dart';

class SubscriptionRepository {
  SubscriptionRepository(this._client);

  final ApiClient _client;

  Future<Subscription> getMySubscription() async {
    final res = await _client.get<Map<String, dynamic>>(
      '/api/v1/subscriptions/me',
    );
    return Subscription.fromJson(res.data!);
  }
}

final subscriptionRepositoryProvider = Provider<SubscriptionRepository>((ref) {
  return SubscriptionRepository(ref.watch(apiClientProvider));
});

final mySubscriptionProvider = FutureProvider.autoDispose<Subscription>((
  ref,
) async {
  return ref.watch(subscriptionRepositoryProvider).getMySubscription();
});

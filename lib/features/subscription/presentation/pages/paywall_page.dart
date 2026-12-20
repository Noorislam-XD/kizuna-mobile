import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:kizuna/core/api/api_client.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import 'package:flutter/services.dart';

class PaywallPage extends ConsumerStatefulWidget {
  const PaywallPage({super.key});

  @override
  ConsumerState<PaywallPage> createState() => _PaywallPageState();
}

class _PaywallPageState extends ConsumerState<PaywallPage> {
  static const play = bool.fromEnvironment('PLAY_STORE');
  static const channel = MethodChannel('kizuna/play');
  static const base = '/api/v1/subscriptions/google';
  Map<String, dynamic>? config;
  String? price;
  String? message;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    if (play) _run('price');
  }

  Future<void> _run(String action) async {
    if (!play || busy) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      if (action == 'manage') {
        await channel.invokeMethod<void>('manage');
        return;
      }
      config = (await api.get<Map<String, dynamic>>('$base/config')).data!;
      if (config!['available'] != true) {
        price = null;
        message = 'Plus is not available yet.';
        return;
      }
      final value = await channel.invokeMethod<String>(action, {
        ...config!,
        'price': price,
      });
      if (action == 'price') {
        price = value;
        return;
      }
      if (value == null) {
        message = 'No purchase completed.';
        return;
      }
      final response = await api.post<Map<String, dynamic>>(
        '$base/verify',
        data: {'token': value},
      );
      if (!mounted) return;
      await ref.read(authControllerProvider.notifier).refresh();
      message = response.data?['active'] == true
          ? 'Your Plus membership is active.'
          : 'No active subscription found.';
    } on PlatformException catch (e) {
      message = e.message ?? 'Google Play unavailable.';
      if (e.code == 'price') price = null;
    } catch (_) {
      message =
          'Could not confirm with Google Play. If charged, use Restore purchases.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final member =
        ref.watch(authControllerProvider).valueOrNull?.isPremium ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('Kizuna Plus')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.workspace_premium_rounded, size: 36),
                    const SizedBox(height: 12),
                    Text(
                      member ? 'Plus member' : 'Free beta',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    if (!play)
                      const Text(
                        'New Plus subscriptions and payments are unavailable during this beta.',
                      ),
                    if (play) ...[
                      if (busy) const LinearProgressIndicator(),
                      if (message != null) Text(message!),
                      if (!member && price != null) ...[
                        Text(
                          '$price per month. Renews automatically until cancelled in Google Play.',
                        ),
                        FilledButton(
                          onPressed: busy ? null : () => _run('buy'),
                          child: Text('Subscribe for $price / month'),
                        ),
                      ],
                      if (!member && price == null && !busy)
                        TextButton(
                          onPressed: () => _run('price'),
                          child: const Text('Check availability'),
                        ),
                      if (config?['available'] == true)
                        TextButton(
                          onPressed: busy ? null : () => _run('restore'),
                          child: const Text('Restore purchases'),
                        ),
                      TextButton(
                        onPressed: busy ? null : () => _run('manage'),
                        child: const Text('Manage in Google Play'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const ListTile(
              leading: Icon(Icons.auto_awesome),
              title: Text('For You'),
              subtitle: Text(
                'Free recommendations use your completed titles and the Kizuna catalogue.',
              ),
            ),
            const ListTile(
              leading: Icon(Icons.workspace_premium_outlined),
              title: Text('Kizuna Ni · Plus'),
              subtitle: Text(
                'The Plus engine ranks recommendations using ratings, lists and community activity.',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => context.push('/recommendations'),
              child: const Text('View recommendations'),
            ),
          ],
        ),
      ),
    );
  }
}

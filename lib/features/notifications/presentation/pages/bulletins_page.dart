import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kizuna/core/config/env.dart';

class BulletinsPage extends StatefulWidget {
  const BulletinsPage({super.key});

  @override
  State<BulletinsPage> createState() => _BulletinsPageState();
}

class _BulletinsPageState extends State<BulletinsPage> {
  final _client = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 30),
  ));
  late Future<List<Map<String, dynamic>>> _items = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final uri = Uri.parse(Env.apiBaseUrl).resolve('/admin/feed');
    final response = await _client.getUri<List<dynamic>>(uri);
    return (response.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((item) => item['kind'] == 2 || item['kind'] == 4)
        .toList();
  }

  @override
  void dispose() {
    _client.close(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kizuna news'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => setState(() => _items = _load()),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _items,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('News unavailable. Try refreshing.'));
          }
          final items = snapshot.data ?? const [];
          if (items.isEmpty) {
            return const Center(child: Text('No updates or announcements yet.'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            itemBuilder: (context, index) => BulletinCard(item: items[index]),
          );
        },
      ),
    );
  }
}

class BulletinCard extends StatelessWidget {
  const BulletinCard({super.key, required this.item});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final release = item['kind'] == 2;
    final link = item['url']?.toString() ?? '';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(release ? 'Android update' : 'Announcement',
                style: TextStyle(color: Theme.of(context).colorScheme.primary)),
            const SizedBox(height: 8),
            Text(item['title']?.toString() ?? '',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            SelectableText(item['body']?.toString() ?? ''),
            if (release && link.startsWith(
                'https://github.com/Noorislam-XD/kizuna-mobile/releases/'))
              TextButton.icon(
                icon: const Icon(Icons.copy),
                label: const Text('Copy release link'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: link));
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Release link copied')),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

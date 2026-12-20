import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/collection_repository.dart';
import '../../domain/models/collection.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';

class CollectionsPage extends ConsumerStatefulWidget {
  const CollectionsPage({super.key});

  @override
  ConsumerState<CollectionsPage> createState() => _CollectionsPageState();
}

class _CollectionsPageState extends ConsumerState<CollectionsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  String get _mediaType => _tabController.index == 0 ? 'anime' : 'manga';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _showPremiumLimitDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1530),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFF7C3AED), width: 1),
        ),
        title: const Row(
          children: [
            Icon(Icons.lock_outline, color: Color(0xFFA78BFA)),
            SizedBox(width: 8),
            Text(
              'List Limit Reached',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: const Text(
          'Free accounts can create up to 3 custom collections.',
          style: TextStyle(color: Colors.white70, fontSize: 14),
        ),

        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          if (!const bool.fromEnvironment('FREE_BETA', defaultValue: true))
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.push('/paywall');
            },
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF7C3AED)),
            child: const Text('Upgrade to Plus'),
          ),
        ],
      ),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final user = ref.read(authControllerProvider).valueOrNull;
    if (user != null && !user.isPremium) {
      final animeCols = ref.read(myCollectionsProvider('anime')).valueOrNull ?? const [];
      final mangaCols = ref.read(myCollectionsProvider('manga')).valueOrNull ?? const [];
      final totalCollections = animeCols.length + mangaCols.length;
      if (totalCollections >= 3) {
        await _showPremiumLimitDialog(context);
        return;
      }
    }

    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    var isPublic = true;
    final mediaType = _mediaType;
    final label = mediaType == 'anime' ? 'Anime' : 'Manga';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('New $label list'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Title *',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Description (optional)',
                  isDense: true,
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Public'),
                value: isPublic,
                onChanged: (v) => setState(() => isPublic = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      await ref.read(collectionRepositoryProvider).create(
            title: titleCtrl.text.trim(),
            description:
                descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
            isPublic: isPublic,
            mediaType: mediaType,
          );
      ref.invalidate(myCollectionsProvider(mediaType));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Lists'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Anime'),
            Tab(text: 'Manga'),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => _create(context, ref),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _CollectionGrid(mediaType: 'anime'),
          _CollectionGrid(mediaType: 'manga'),
        ],
      ),
    );
  }
}

class _CollectionGrid extends ConsumerWidget {
  const _CollectionGrid({required this.mediaType});

  final String mediaType;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myCollectionsProvider(mediaType));
    final label = mediaType == 'anime' ? 'anime' : 'manga';
    return RefreshIndicator(
      onRefresh: () async =>
          ref.refresh(myCollectionsProvider(mediaType).future),
      child: async.when(
        data: (collections) {
          if (collections.isEmpty) {
            return Center(
              child: Text('No $label lists yet. Tap + to create one.'),
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.78,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: collections.length,
            itemBuilder: (_, i) => _CollectionCard(collection: collections[i]),
          );
        },
        error: (e, _) => Center(child: Text(e.toString())),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _CollectionCard extends StatelessWidget {
  const _CollectionCard({required this.collection});

  final Collection collection;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/collections/${collection.id}'),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: collection.coverImageUrl == null
                  ? ColoredBox(
                      color: const Color(0xFFE0E0E0),
                      child: Center(
                        child: Icon(
                          collection.mediaType == 'manga'
                              ? Icons.menu_book
                              : Icons.collections_bookmark,
                          size: 36,
                        ),
                      ),
                    )
                  : CachedNetworkImage(
                      imageUrl: collection.coverImageUrl!,
                      fit: BoxFit.cover,
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    collection.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '${collection.itemCount} items',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

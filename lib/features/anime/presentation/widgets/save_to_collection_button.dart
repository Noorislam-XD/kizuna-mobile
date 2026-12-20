import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../collections/data/collection_repository.dart';
import '../../../collections/domain/models/collection.dart';

/// A button that lets the user save an anime (by AniList ID) to one of their
/// existing collections, or create a quick new one.
class SaveToCollectionButton extends ConsumerStatefulWidget {
  const SaveToCollectionButton({
    super.key,
    required this.anilistId,
    required this.animeTitle,
  });

  final int anilistId;
  final String animeTitle;

  @override
  ConsumerState<SaveToCollectionButton> createState() =>
      _SaveToCollectionButtonState();
}

class _SaveToCollectionButtonState
    extends ConsumerState<SaveToCollectionButton> {
  final bool _loading = false;

  Future<void> _openSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _CollectionPickerSheet(
        anilistId: widget.anilistId,
        animeTitle: widget.animeTitle,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: _loading ? null : _openSheet,
      icon: const Icon(Icons.bookmark_add_outlined, size: 18),
      label: const Text('Save to collection'),
    );
  }
}

// ---------------------------------------------------------------------------
// Sheet
// ---------------------------------------------------------------------------

class _CollectionPickerSheet extends ConsumerStatefulWidget {
  const _CollectionPickerSheet({
    required this.anilistId,
    required this.animeTitle,
  });

  final int anilistId;
  final String animeTitle;

  @override
  ConsumerState<_CollectionPickerSheet> createState() =>
      _CollectionPickerSheetState();
}

class _CollectionPickerSheetState
    extends ConsumerState<_CollectionPickerSheet> {
  List<Collection>? _collections;
  bool _loading = true;
  String? _error;
  final _newTitleController = TextEditingController();
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _newTitleController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cols = await ref.read(myCollectionsProvider('anime').future);
      if (mounted) setState(() => _collections = cols);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addTo(Collection collection) async {
    setState(() => _creating = true);
    try {
      await ref
          .read(collectionRepositoryProvider)
          .addItem(collection.id, widget.anilistId, mediaType: 'anime');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added to "${collection.title}"')),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _createAndAdd() async {
    final title = _newTitleController.text.trim();
    if (title.isEmpty) return;
    setState(() => _creating = true);
    try {
      final col = await ref
          .read(collectionRepositoryProvider)
          .create(title: title, mediaType: 'anime');
      await ref
          .read(collectionRepositoryProvider)
          .addItem(col.id, widget.anilistId, mediaType: 'anime');
      ref.invalidate(myCollectionsProvider('anime'));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Created "$title" and added anime.')),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Save to collection',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          // New collection row
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newTitleController,
                    decoration: const InputDecoration(
                      hintText: 'New collection name…',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    textCapitalization: TextCapitalization.words,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _creating ? null : _createAndAdd,
                  child: const Text('Create'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Divider(),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            )
          else if (_collections == null || _collections!.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No collections yet. Create one above.'),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _collections!.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final c = _collections![i];
                  return ListTile(
                    leading: const Icon(Icons.collections_bookmark_outlined),
                    title: Text(c.title),
                    subtitle: Text('${c.itemCount} items'),
                    trailing: _creating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.add, size: 20),
                    onTap: _creating ? null : () => _addTo(c),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

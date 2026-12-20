import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/collection_repository.dart';
import '../../domain/models/collection.dart';

/// Opens a bottom sheet to edit an existing collection's metadata.
Future<Collection?> showEditCollectionSheet(
    BuildContext context, Collection collection) {
  return showModalBottomSheet<Collection>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _EditCollectionSheet(collection: collection),
  );
}

class _EditCollectionSheet extends ConsumerStatefulWidget {
  const _EditCollectionSheet({required this.collection});

  final Collection collection;

  @override
  ConsumerState<_EditCollectionSheet> createState() =>
      _EditCollectionSheetState();
}

class _EditCollectionSheetState
    extends ConsumerState<_EditCollectionSheet> {
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _coverUrl;
  late bool _isPublic;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.collection.title);
    _description =
        TextEditingController(text: widget.collection.description ?? '');
    _coverUrl =
        TextEditingController(text: widget.collection.coverImageUrl ?? '');
    _isPublic = widget.collection.isPublic;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _coverUrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      final updated = await ref.read(collectionRepositoryProvider).update(
            widget.collection.id,
            title: _title.text.trim(),
            description: _description.text.trim().isEmpty
                ? null
                : _description.text.trim(),
            coverImageUrl: _coverUrl.text.trim().isEmpty
                ? null
                : _coverUrl.text.trim(),
            isPublic: _isPublic,
          );
      if (mounted) Navigator.of(context).pop(updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + viewInsets),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Edit collection',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          TextFormField(
            controller: _title,
            decoration: const InputDecoration(
              labelText: 'Title *',
              isDense: true,
            ),
            maxLength: 100,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _description,
            decoration: const InputDecoration(
              labelText: 'Description',
              isDense: true,
            ),
            maxLines: 3,
            maxLength: 500,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _coverUrl,
            decoration: const InputDecoration(
              labelText: 'Cover image URL',
              isDense: true,
            ),
            keyboardType: TextInputType.url,
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Public'),
            subtitle: const Text('Anyone can see this collection'),
            value: _isPublic,
            onChanged: (v) => setState(() => _isPublic = v),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Save'),
          ),
        ],
      ),
    );
  }
}

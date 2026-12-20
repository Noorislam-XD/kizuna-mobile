import 'package:kizuna/features/safety.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/feed_repository.dart';
import '../../domain/models/post.dart';

/// Opens a bottom sheet to edit a post's body text.
Future<Post?> showEditPostSheet(BuildContext context, Post post) {
  return showModalBottomSheet<Post>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _EditPostSheet(post: post),
  );
}

class _EditPostSheet extends ConsumerStatefulWidget {
  const _EditPostSheet({required this.post});

  final Post post;

  @override
  ConsumerState<_EditPostSheet> createState() => _EditPostSheetState();
}

class _EditPostSheetState extends ConsumerState<_EditPostSheet> {
  late final TextEditingController _bodyCtrl;
  late final TextEditingController _imageCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _bodyCtrl = TextEditingController(text: widget.post.body ?? '');
    _imageCtrl = TextEditingController(
      text: widget.post.imageUrls.isNotEmpty ? widget.post.imageUrls.first : '',
    );
  }

  @override
  void dispose() {
    _bodyCtrl.dispose();
    _imageCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!await ensureTerms(context, ref) || !mounted) return;
    final body = _bodyCtrl.text.trim();
    final imageUrl = _imageCtrl.text.trim();
    final imageUrls = imageUrl.isNotEmpty ? [imageUrl] : <String>[];
    if (body.isEmpty && imageUrls.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      final updated = await ref
          .read(feedRepositoryProvider)
          .updatePost(
            widget.post.id,
            body: body.isNotEmpty ? body : null,
            imageUrls: imageUrls,
          );
      if (mounted) Navigator.of(context).pop(updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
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
          const Text(
            'Edit post',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _bodyCtrl,
            minLines: 3,
            maxLines: 8,
            maxLength: 4000,
            autofocus: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'What do you want to say?',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _imageCtrl,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'Image URL (optional)',
              prefixIcon: Icon(Icons.image_outlined),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save'),
          ),
        ],
      ),
    );
  }
}

import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../anime/data/anime_repository.dart';
import '../../../anime/domain/models/anime.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../data/user_repository.dart';

/// Page to manage the up-to-8 showcase anime pinned on a user's public profile.
class ShowcaseEditorPage extends ConsumerStatefulWidget {
  const ShowcaseEditorPage({super.key});

  @override
  ConsumerState<ShowcaseEditorPage> createState() => _ShowcaseEditorPageState();
}

class _ShowcaseEditorPageState extends ConsumerState<ShowcaseEditorPage> {
  List<AnimeSummary> _pinned = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadExisting();
  }

  Future<void> _loadExisting() async {
    final user = ref.read(authControllerProvider).valueOrNull;
    if (user == null) return;
    final ids = user.showcaseAnimeIds;
    if (ids.isEmpty) return;
    final repo = ref.read(animeRepositoryProvider);
    final results = await Future.wait(ids.map((id) => repo.detail(id)));
    if (mounted) {
      setState(() {
        _pinned = results
            .map((d) => AnimeSummary(
                  anilistId: d.anilistId,
                  titleEnglish: d.titleEnglish,
                  titleRomaji: d.titleRomaji,
                  coverImageUrl: d.coverImageUrl,
                ))
            .toList();
      });
    }
  }

  Future<void> _addAnime() async {
    if (_pinned.length >= 8) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Maximum 8 showcase anime.')));
      return;
    }
    final picked = await _showPicker(context, ref);
    if (picked == null || !mounted) return;
    if (_pinned.any((a) => a.anilistId == picked.anilistId)) return;
    setState(() => _pinned.add(picked));
  }

  void _remove(int anilistId) {
    setState(() => _pinned.removeWhere((a) => a.anilistId == anilistId));
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(userRepositoryProvider).updateMe(
            showcaseAnimeIds: _pinned.map((a) => a.anilistId).toList(),
          );
      await ref.read(authControllerProvider.notifier).refresh();
      if (mounted) Navigator.of(context).pop();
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Showcase Anime'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Save'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'Pin up to 8 anime on your public profile.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: ReorderableListView.builder(
              itemCount: _pinned.length,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              onReorderItem: (oldIndex, newIndex) {
                setState(() {
                  final item = _pinned.removeAt(oldIndex);
                  _pinned.insert(newIndex, item);
                });
              },
              itemBuilder: (_, i) {
                final a = _pinned[i];
                return ListTile(
                  key: ValueKey(a.anilistId),
                  leading: a.coverImageUrl == null
                      ? const CircleAvatar(
                          child: Icon(Icons.movie_outlined))
                      : CircleAvatar(
                          backgroundImage:
                              CachedNetworkImageProvider(a.coverImageUrl!),
                        ),
                  title: Text(a.displayTitle,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () => _remove(a.anilistId),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: _pinned.length < 8
          ? FloatingActionButton.extended(
              onPressed: _addAnime,
              icon: const Icon(Icons.add),
              label: Text('Add (${_pinned.length}/8)'),
            )
          : null,
    );
  }
}

// ---------------------------------------------------------------------------
// Inline anime picker sheet
// ---------------------------------------------------------------------------

Future<AnimeSummary?> _showPicker(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<AnimeSummary>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _PickerSheet(ref: ref),
  );
}

class _PickerSheet extends StatefulWidget {
  const _PickerSheet({required this.ref});

  final WidgetRef ref;

  @override
  State<_PickerSheet> createState() => _PickerSheetState();
}

class _PickerSheetState extends State<_PickerSheet> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  String _q = '';
  List<AnimeSummary> _results = const [];
  bool _loading = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(v));
  }

  Future<void> _search(String q) async {
    if (q.trim().length < 2) {
      setState(() {
        _q = q;
        _results = const [];
        _loading = false;
      });
      return;
    }
    setState(() {
      _q = q;
      _loading = true;
    });
    try {
      final page = await widget.ref.read(animeRepositoryProvider).search(q);
      if (!mounted || _q != q) return;
      setState(() {
        _results = page.items;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: insets),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.65,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                controller: _ctrl,
                autofocus: true,
                onChanged: _onChanged,
                decoration: const InputDecoration(
                  hintText: 'Search anime…',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_q.trim().length < 2) {
      return const Center(child: Text('Type 2+ characters.'));
    }
    if (_results.isEmpty) return const Center(child: Text('No results.'));
    return ListView.separated(
      itemCount: _results.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final a = _results[i];
        return ListTile(
          leading: a.coverImageUrl == null
              ? const Icon(Icons.movie_outlined, size: 40)
              : ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: CachedNetworkImage(
                      imageUrl: a.coverImageUrl!,
                      width: 36,
                      height: 50,
                      fit: BoxFit.cover),
                ),
          title: Text(a.displayTitle,
              maxLines: 1, overflow: TextOverflow.ellipsis),
          onTap: () => Navigator.of(context).pop(a),
        );
      },
    );
  }
}

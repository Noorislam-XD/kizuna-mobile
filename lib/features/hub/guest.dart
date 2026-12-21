import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/theme_provider.dart';
import 'home.dart';
import '../tracking/presentation/pages/import_page.dart';

const _key = 'guest.progress.v1';

class _Title {
  _Title(Map<String, dynamic> row)
    : id = row['media_id'].toString(),
      name = row['title'],
      native = row['native_title'] ?? '',
      anime = row['kind'] == 'anime',
      year = row['year'],
      episodes = row['episodes'];
  final String id, name, native;
  final int? year, episodes;
  final bool anime;
  late final index = '$name $native'.toLowerCase();
  String get unit => anime ? 'Episode' : 'Chapter';
}

final guestDataProvider = Provider<Future<String>>(
  (ref) => rootBundle.loadString('assets/catalogue.json'),
);
Future<List<_Title>> _catalogue(Future<String> source) async {
  final json = await source;
  return (jsonDecode(json) as List).map((row) => _Title(row)).toList();
}

class GuestLibrary extends ConsumerStatefulWidget {
  const GuestLibrary({super.key});
  @override
  ConsumerState<GuestLibrary> createState() => _GuestState();
}

class _GuestState extends ConsumerState<GuestLibrary> {
  final query = TextEditingController();
  late final Future<List<_Title>> titles;
  late Map<String, int> progress;
  bool library = false;
  bool saving = false;
  int kind = 0;
  String term = '';

  @override
  void initState() {
    super.initState();
    titles = _catalogue(ref.read(guestDataProvider));
    final raw = ref.read(sharedPreferencesProvider).getString(_key);
    progress = Map<String, int>.from(jsonDecode(raw ?? '{}'));
    library = progress.isNotEmpty;
  }

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<int> _import(Map<String, int> entries) async {
    final next = {...entries, ...progress};
    final added = next.length - progress.length;
    final ok = await ref
        .read(sharedPreferencesProvider)
        .setString(_key, jsonEncode(next));
    if (!ok) throw StateError('Could not save');
    if (mounted) {
      query.clear();
      setState(() {
        progress = next;
        library = true;
        kind = 0;
        term = '';
      });
    }
    return added;
  }

  Future<void> save(_Title title, int? count) async {
    if (saving) return;
    final next = Map.of(progress);
    if (count != null) {
      next[title.id] = count;
    } else {
      next.remove(title.id);
    }
    setState(() => saving = true);
    try {
      final ok = await ref
          .read(sharedPreferencesProvider)
          .setString(_key, jsonEncode(next));
      if (!mounted) return;
      if (!ok) throw StateError('Write failed');
      final added = !progress.containsKey(title.id);
      setState(() => progress = next);
      if (added || count == null) {
        final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(
              added
                  ? 'Added to your guest library'
                  : 'Removed from this device',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not save. Check device storage and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> edit(_Title item) async {
    var current = progress[item.id].toString();
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        content: TextFormField(
          initialValue: current,
          onChanged: (v) => current = v,
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: item.anime ? 'Episodes watched' : 'Chapters read',
          ),
          onFieldSubmitted: (v) {
            if (int.tryParse(v) != null) Navigator.pop(ctx, int.parse(v));
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, -1),
            child: const Text('Remove'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(current);
              if (value != null) Navigator.pop(ctx, value);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result == null || !mounted) return;
    if (result < 0) {
      final remove = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Remove from library?'),
          content: Text(
            'This will clear your progress for ${item.name} on this device.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove'),
            ),
          ],
        ),
      );
      if (remove != true || !mounted) return;
    }
    await save(item, result < 0 ? null : result);
  }

  void changeTab(bool saved) {
    query.clear();
    setState(() {
      kind = 0;
      term = '';
      library = saved;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Guest library'),
        actions: [
          IconButton(
            tooltip: 'Import anime',
            icon: const Icon(Icons.file_upload_outlined),
            onPressed: saving
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ImportPage(guest: _import),
                    ),
                  ),
          ),
        ],
      ),
      body: SafeArea(
        child: FutureBuilder<List<_Title>>(
          future: titles,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(
                child: Text('The offline catalogue could not load.'),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final all = snapshot.requireData;
            final matches = all
                .where(
                  (t) =>
                      (!library || progress.containsKey(t.id)) &&
                      (kind == 0 || t.anime == (kind == 1)) &&
                      (term.isEmpty || t.index.contains(term)),
                )
                .toList();
            if (library) {
              final order = {
                for (final (idx, id) in progress.keys.indexed) id: idx,
              };
              matches.sort((a, b) => order[b.id]!.compareTo(order[a.id]!));
            }
            return ListView.builder(
              key: ValueKey(library),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              itemCount: 2 + matches.length,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (MediaQuery.viewInsetsOf(context).bottom == 0)
                        Panorama(
                          height: 130,
                          asset: 'festival',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                library
                                    ? '${progress.length} saved'
                                    : 'Explore offline',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Saved on this device only. Guest progress stays separate from your account.',
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 14),
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: false, label: Text('Explore')),
                          ButtonSegment(value: true, label: Text('My list')),
                        ],
                        selected: {library},
                        onSelectionChanged: (s) => changeTab(s.first),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: query,
                        onChanged: (v) =>
                            setState(() => term = v.trim().toLowerCase()),
                        decoration: InputDecoration(
                          hintText: library
                              ? 'Search my list'
                              : 'Search anime and manga',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: query.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  onPressed: () {
                                    query.clear();
                                    setState(() => term = '');
                                  },
                                  icon: const Icon(Icons.close),
                                ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final (idx, label) in [
                            'All',
                            'Anime',
                            'Manga',
                          ].indexed)
                            ChoiceChip(
                              label: Text(label),
                              selected: kind == idx,
                              showCheckmark: false,
                              onSelected: (_) => setState(() => kind = idx),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (matches.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text(
                            library && progress.isEmpty
                                ? 'Find a title in Explore and tap + to save it.'
                                : 'No matching titles. Try another spelling or filter.',
                          ),
                        ),
                    ],
                  );
                }
                if (i > matches.length) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: Text(
                      'Catalogue facts from Wikidata · December 2026',
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                final t = matches[i - 1];
                final n = progress[t.id];
                final meta = [
                  t.anime ? 'Anime' : 'Manga',
                  if (t.year != null) t.year.toString(),
                  if (n != null) '${t.unit} $n',
                  if (n == null && t.anime && t.episodes != null)
                    '${t.episodes} episodes',
                ].join('  ·  ');
                return Card(
                  key: ValueKey(t.id),
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    leading: CircleAvatar(
                      backgroundColor: t.anime
                          ? colors.primaryContainer
                          : colors.tertiaryContainer,
                      child: Icon(
                        t.anime ? Icons.live_tv : Icons.menu_book,
                        color: t.anime
                            ? colors.onPrimaryContainer
                            : colors.onTertiaryContainer,
                      ),
                    ),
                    title: Text(
                      t.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(meta),
                    onTap: saving
                        ? null
                        : () => n == null ? save(t, 0) : edit(t),
                    trailing: IconButton(
                      tooltip: n == null
                          ? 'Add ${t.name}'
                          : 'Next ${t.unit.toLowerCase()}',
                      onPressed: saving || n == 999999
                          ? null
                          : () => save(t, n == null ? 0 : n + 1),
                      icon: Icon(
                        n == null ? Icons.add : Icons.add_circle,
                        color: colors.primary,
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

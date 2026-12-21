import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_client.dart';
import '../../../profile/data/profile_repository.dart';
import '../../data/anime_import.dart';
import '../../data/tracking_repository.dart';

typedef GuestImport = Future<int> Function(Map<String, int> progress);

class ImportPage extends ConsumerStatefulWidget {
  const ImportPage({super.key, this.guest});
  final GuestImport? guest;
  @override
  ConsumerState<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends ConsumerState<ImportPage> {
  bool busy = false;
  bool unmatched = false;
  String? error, notice;
  ImportReview? review;
  int get selected => review?.rows.where((r) => r.selected).length ?? 0;
  Future<void> choose() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
      notice = null;
    });
    try {
      // Android providers often classify .xml.gz as an arbitrary binary file.
      final file = await openFile();
      if (file == null) return;
      if (await file.length() > importFileLimit) {
        throw const FormatException('Choose a list under 12 MB.');
      }
      final bytes = await file.readAsBytes();
      final catalogue = await rootBundle.loadString('assets/catalogue.json');
      final result = await compute(parseAnimeExport, (bytes, catalogue));
      if (mounted) {
        setState(() {
          review = result;
          unmatched = result.rows.every((r) => r.match == null);
        });
      }
    } on FormatException catch (e) {
      if (mounted) {
        setState(
          () => error = e.message.length < 100
              ? e.message
              : 'Could not read that list. Check the format.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Could not open the file. Try a MAL XML, XML.GZ or AniList JSON export.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> match(ImportedEntry row) async {
    final choice = await showSearch<CatalogueChoice?>(
      context: context,
      delegate: _Search(review!.choices),
    );
    if (!mounted || choice == null) return;
    setState(() {
      if (review!.rows.any((r) => r != row && r.match?.id == choice.id)) {
        error = 'This title already appears in your preview.';
        return;
      }
      error = null;
      row.match = choice;
      row.selected = true;
      row.reason = null;
    });
  }

  Future<void> save() async {
    if (busy || selected == 0) return;
    final rows = review!.rows.where((r) => r.selected).toList();
    setState(() {
      busy = true;
      error = null;
    });
    var added = 0, existing = 0, done = 0;
    try {
      if (widget.guest != null) {
        added = await widget.guest!({
          for (final r in rows) r.match!.id.toString(): r.progress,
        });
        existing = rows.length - added;
      } else {
        final client = ref.read(apiClientProvider);
        while (done < rows.length) {
          final chunk = rows.skip(done).take(250).toList();
          final response = await client.post<Map<String, dynamic>>(
            '/api/v1/tracking/import/anime',
            data: {'entries': chunk.map((r) => r.toRequest()).toList()},
          );
          added += response.data!['added'] as int;
          existing += response.data!['existing'] as int;
          done += chunk.length;
          if (!mounted) return;
          setState(() => notice = 'Checked $done of ${rows.length}');
        }
      }
      if (!mounted) return;
      setState(() {
        notice =
            'Added $added titles. Kept $existing existing entries unchanged. ${review!.rows.length - rows.length + review!.ignored} skipped.';
        review = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          error =
              'Import stopped after $done of ${rows.length}. You can retry safely. Existing progress will be kept.';
          notice = null;
        });
      }
    } finally {
      if (mounted) {
        if (widget.guest == null) {
          ref.invalidate(mediaTrackingListProvider);
          ref.invalidate(trackingListProvider);
          ref.invalidate(trackingByAnilistProvider);
          ref.invalidate(myStatsProvider);
        }
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = review;
    final missing = data?.rows.where((row) => row.match == null).length ?? 0;
    final rows =
        data?.rows.where((r) => !unmatched || r.match == null).toList() ?? [];
    final cs = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Import anime')),
        body: SafeArea(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: rows.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (notice != null)
                      Card(
                        color: cs.primaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            notice!,
                            style: TextStyle(color: cs.onPrimaryContainer),
                          ),
                        ),
                      ),
                    if (data == null) ...[
                      const SizedBox(height: 12),
                      Icon(
                        Icons.library_add_outlined,
                        color: cs.primary,
                        size: 48,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Bring your watchlist',
                        style: Theme.of(context).textTheme.headlineSmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'MyAnimeList',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Text(
                        'Export your anime list and choose the XML or XML.GZ file. No need to unzip it.',
                      ),
                      const SelectableText(
                        'https://myanimelist.net/panel.php?go=export',
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'AniList',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Text(
                        'Choose a JSON backup containing anime list entries with media titles, status and progress.',
                      ),
                      const SizedBox(height: 20),
                      Text(
                        widget.guest == null
                            ? 'Preview matches before saving. Only selected titles, episode counts, statuses and compatible scores are sent to Kizuna. Existing entries stay unchanged.'
                            : 'Guest mode saves titles and episode counts on this device. Existing progress stays unchanged. Status and score require an account.',
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Up to 12 MB. Your original file stays on this device.',
                      ),
                    ],
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(error!, style: TextStyle(color: cs.error)),
                      ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: busy ? null : choose,
                      icon: const Icon(Icons.folder_open_outlined),
                      label: Text(
                        data == null
                            ? 'Choose list file'
                            : 'Choose another file',
                      ),
                    ),
                    if (busy) const LinearProgressIndicator(),
                    if (data != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        '$selected selected  ·  $missing need review  ·  ${data.ignored} unreadable',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const Text(
                        'Tap a title to change its match. Unchecked entries are skipped.',
                      ),
                      Wrap(
                        spacing: 10,
                        children: [
                          FilterChip(
                            label: const Text('Needs review'),
                            selected: unmatched,
                            onSelected: busy
                                ? null
                                : (v) => setState(() => unmatched = v),
                          ),
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => setState(() {
                                    final clear = selected > 0;
                                    for (final r in data.rows) {
                                      r.selected = !clear && r.match != null;
                                    }
                                  }),
                            child: Text(
                              selected > 0
                                  ? 'Clear selection'
                                  : 'Select matched',
                            ),
                          ),
                        ],
                      ),
                      if (unmatched && missing == 0)
                        const Text('All titles matched.'),
                    ],
                  ],
                );
              }
              final row = rows[i - 1];
              return ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: busy ? null : () => match(row),
                leading: row.match == null
                    ? const Icon(Icons.search)
                    : Checkbox(
                        value: row.selected,
                        onChanged: busy
                            ? null
                            : (v) => setState(() => row.selected = v ?? false),
                      ),
                title: Text(
                  row.source,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${row.match?.title ?? row.reason}\n${row.progress} episodes · ${row.status}${row.score == null ? "" : " · ${row.score}/10"}',
                ),
                trailing: const Icon(Icons.chevron_right),
              );
            },
          ),
        ),
        bottomNavigationBar: data == null
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton(
                    onPressed: busy || selected == 0 ? null : save,
                    child: Text('Import $selected titles'),
                  ),
                ),
              ),
      ),
    );
  }
}

class _Search extends SearchDelegate<CatalogueChoice?> {
  _Search(this.choices);
  final List<CatalogueChoice> choices;
  @override
  List<Widget> buildActions(BuildContext context) => [
    IconButton(icon: const Icon(Icons.clear), onPressed: () => query = ''),
  ];
  @override
  Widget buildLeading(BuildContext context) =>
      BackButton(onPressed: () => close(context, null));
  @override
  Widget buildResults(BuildContext context) => buildSuggestions(context);
  @override
  Widget buildSuggestions(BuildContext context) {
    final key = titleKey(query);
    final result = choices
        .where(
          (c) =>
              titleKey(c.title).contains(key) ||
              titleKey(c.native).contains(key),
        )
        .take(60)
        .toList();
    if (result.isEmpty) {
      return const Center(child: Text('No catalogue matches'));
    }
    return ListView.builder(
      itemCount: result.length,
      itemBuilder: (context, i) {
        final item = result[i];
        return ListTile(
          title: Text(item.title),
          subtitle: Text(
            [
              if (item.year != null) item.year,
              if (item.episodes != null) '${item.episodes} episodes',
              item.native,
            ].join(' · '),
          ),
          onTap: () => close(context, item),
        );
      },
    );
  }
}

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:xml/xml.dart';

const importFileLimit = 12 * 1024 * 1024;
const _expandedLimit = 20 * 1024 * 1024;

class _BoundedOutput implements Sink<List<int>> {
  final data = BytesBuilder(copy: true);
  @override
  void add(List<int> bytes) {
    if (data.length + bytes.length > _expandedLimit) {
      throw const FormatException('The expanded list is larger than 20 MB.');
    }
    data.add(bytes);
  }

  @override
  void close() {}
}

String titleKey(String title) =>
    title.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');

class CatalogueChoice {
  const CatalogueChoice(
    this.id,
    this.title,
    this.native,
    this.year,
    this.episodes,
  );
  final int id;
  final String title, native;
  final int? year, episodes;
}

class ImportedEntry {
  ImportedEntry(
    this.source,
    this.status,
    this.progress,
    this.score,
    this.match,
    this.reason,
  );
  final String source, status;
  final int progress;
  final double? score;
  CatalogueChoice? match;
  String? reason;
  bool selected = true;
  Map<String, dynamic> toRequest() => {
    'media_id': match!.id,
    'progress': progress,
    'status': status,
    if (score != null) 'score': score,
  };
}

class ImportReview {
  const ImportReview(this.rows, this.choices, this.ignored);
  final List<ImportedEntry> rows;
  final List<CatalogueChoice> choices;
  final int ignored;
}

const _statuses = {
  'watching': 'watching',
  'current': 'watching',
  'repeating': 'watching',
  '1': 'watching',
  'completed': 'completed',
  '2': 'completed',
  'onhold': 'paused',
  'paused': 'paused',
  '3': 'paused',
  'dropped': 'dropped',
  '4': 'dropped',
  'plantowatch': 'planning',
  'planning': 'planning',
  '6': 'planning',
};

/// No export leaves the device. Only catalogue IDs, progress, status and scores
/// chosen by the user are eligible for submission.
ImportReview parseAnimeExport((Uint8List, String) input) {
  final (bytes, catalogue) = input;
  if (bytes.isEmpty || bytes.length > importFileLimit) {
    throw const FormatException('Choose a nonempty file up to 12 MB.');
  }
  Uint8List raw = bytes;
  if (bytes.length >= 2 && bytes[0] == 0x1f && bytes[1] == 0x8b) {
    final output = _BoundedOutput();
    final decoder = gzip.decoder.startChunkedConversion(output);
    for (int i = 0; i < bytes.length; i += 4096) {
      decoder.add(
        Uint8List.sublistView(bytes, i, (i + 4096).clamp(0, bytes.length)),
      );
    }
    decoder.close();
    raw = output.data.takeBytes();
  }
  final text = utf8.decode(raw).trim();
  final choices = <CatalogueChoice>[];
  final index = <String, Set<CatalogueChoice>>{};
  for (final m in jsonDecode(catalogue) as List) {
    if (m['kind'] != 'anime') continue;
    final choice = CatalogueChoice(
      m['media_id'],
      m['title'],
      m['native_title'] ?? '',
      m['year'],
      m['episodes'],
    );
    choices.add(choice);
    for (final name in [choice.title, choice.native]) {
      final key = titleKey(name);
      if (key.isNotEmpty) (index[key] ??= {}).add(choice);
    }
  }
  final rows = <ImportedEntry>[];
  int ignored = 0;
  final ids = <int>{};
  void add(
    List<dynamic> aliases,
    Object? state,
    Object? progress,
    Object? score,
    Object? episodes,
  ) {
    if (rows.length + ignored >= 10000) {
      throw const FormatException('Import up to 10,000 entries at a time.');
    }
    final names = aliases
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty && s.length <= 512)
        .toList();
    final status = _statuses[titleKey(state?.toString() ?? '')];
    final count = int.tryParse((progress ?? 0).toString());
    final rating = double.tryParse((score ?? 0).toString());
    if (names.isEmpty ||
        status == null ||
        count == null ||
        count < 0 ||
        count > 100000) {
      ignored++;
      return;
    }
    final total = int.tryParse('$episodes');
    var matches = <CatalogueChoice>{};
    for (final name in names) {
      matches.addAll(index[titleKey(name)] ?? const {});
    }
    if (matches.length > 1 && total != null && total > 0) {
      final narrowed = matches.where((m) => m.episodes == total).toSet();
      if (narrowed.isNotEmpty) matches = narrowed;
    }
    var match = matches.length == 1 ? matches.single : null;
    String? reason;
    if (match == null) {
      reason = matches.isEmpty ? 'No exact match' : 'Several possible matches';
    } else if (!ids.add(match.id)) {
      reason = 'Duplicate in file';
      match = null;
    }
    final row = ImportedEntry(
      names.first,
      status,
      count,
      rating != null && rating > 0 && rating <= 10 ? rating : null,
      match,
      reason,
    );
    row.selected = match != null;
    rows.add(row);
  }

  if (text.startsWith('<')) {
    if (RegExp(r'<!\s*(DOCTYPE|ENTITY)', caseSensitive: false).hasMatch(text)) {
      throw const FormatException(
        'Use an unmodified MyAnimeList export without a DTD.',
      );
    }
    final doc = XmlDocument.parse(text);
    if (doc.rootElement.name.local != 'myanimelist') {
      throw const FormatException('Choose a MyAnimeList anime XML export.');
    }
    for (final node in doc.rootElement.findElements('anime')) {
      String? field(String key) => node.getElement(key)?.innerText.trim();
      add(
        [field('series_title')],
        field('my_status'),
        field('my_watched_episodes'),
        field('my_score'),
        field('series_episodes'),
      );
    }
  } else {
    final json = jsonDecode(text);
    dynamic collection = json;
    if (collection is Map) collection = collection['data'] ?? collection;
    if (collection is Map) {
      collection = collection['MediaListCollection'] ?? collection;
    }
    if (collection is Map) {
      collection = collection['lists'] ?? collection['entries'];
    }
    if (collection is! List) {
      throw const FormatException('Choose an AniList JSON list backup.');
    }
    for (final group in collection) {
      final entries = group is Map && group['entries'] is List
          ? group['entries'] as List
          : [group];
      for (final row in entries) {
        if (row is! Map || row['media'] is! Map) {
          ignored++;
          continue;
        }
        final media = row['media'];
        if (media['type'] == 'MANGA') {
          ignored++;
          continue;
        }
        final name = media['title'];
        final names = name is Map
            ? [
                name['romaji'],
                name['english'],
                name['native'],
                name['userPreferred'],
              ]
            : [name];
        final rawScore = row['scoreRaw'];
        final score = rawScore is num ? rawScore / 10 : row['score'];
        add(names, row['status'], row['progress'], score, media['episodes']);
      }
    }
  }
  if (rows.isEmpty) {
    throw const FormatException(
      'No anime entries found. Check the file format and list type.',
    );
  }
  return ImportReview(rows, choices, ignored);
}

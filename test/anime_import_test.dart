import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kizuna/features/tracking/data/anime_import.dart';
import 'package:kizuna/features/tracking/presentation/pages/import_page.dart';

const catalogue = """[
{"kind":"anime","media_id":101,"title":"Test & Go!","native_title":"試験","episodes":13},
{"kind":"anime","media_id":102,"title":"Remake","episodes":12},
{"kind":"anime","media_id":103,"title":"Remake","episodes":16},
{"kind":"manga","media_id":104,"title":"Paperback"}
]""";

ImportReview parse(String value, {bool compress = false}) {
  final bytes = utf8.encode(value);
  return parseAnimeExport((
    compress ? Uint8List.fromList(gzip.encode(bytes)) : bytes,
    catalogue,
  ));
}

void main() {
  const xml = """<?xml version="1.0"?><myanimelist>
 <anime><series_title><![CDATA[Test & Go!]]></series_title><series_animedb_id>102</series_animedb_id><my_status>On-Hold</my_status><my_watched_episodes>7</my_watched_episodes><my_score>8</my_score></anime>
 <anime><series_title>試験</series_title><my_status>1</my_status></anime>
 <anime><series_title>Paperback</series_title><my_status>Plan to Watch</my_status></anime>
 <anime><series_title>Remake</series_title><my_status>Completed</my_status></anime>
 <anime><series_title>Remake</series_title><series_episodes>16</series_episodes><my_status>2</my_status></anime>
 <anime><series_title>Bad</series_title><my_status>invalid</my_status></anime>
 </myanimelist>""";
  for (final gzip in [false, true]) {
    test(
      'MAL uses local IDs and leaves ambiguous and duplicate titles for review, gzip $gzip',
      () {
        final result = parse(xml, compress: gzip);
        expect(result.rows.first.toRequest(), {
          'media_id': 101,
          'status': 'paused',
          'progress': 7,
          'score': 8,
        });
        expect(result.rows[1].reason, 'Duplicate in file');
        expect(result.rows[2].status, 'planning');
        expect(result.rows[2].match, isNull);
        expect(result.rows[3].reason, 'Several possible matches');
        expect(result.rows.last.toRequest(), {
          'media_id': 103,
          'status': 'completed',
          'progress': 0,
        });
        expect(result.rows.where((row) => row.selected), hasLength(2));
        expect(result.ignored, 1);
      },
    );
  }
  test(
    'AniList collections support native titles and raw scores, skipping manga',
    () {
      final result = parse(
        """{"data":{"MediaListCollection":{"lists":[{"entries":[
    {"media":{"title":{"romaji":"Alternate","native":"試験"}},"status":"CURRENT","progress":4,"scoreRaw":85},
    {"media":{"title":"Paperback","type":"MANGA"},"status":"CURRENT"}
    ]}]}}}""",
      );
      expect(result.rows.single.toRequest(), {
        'media_id': 101,
        'status': 'watching',
        'progress': 4,
        'score': 8.5,
      });
      expect(result.ignored, 1);
    },
  );
  test('Invalid, empty and DTD inputs fail before review', () {
    for (final bad in [
      '',
      '<other/>',
      '<!DOCTYPE x>$xml',
      '[]',
      '[{"media":{"title":"TEST"},"progress":-1,"status":"CURRENT"}]',
    ]) {
      expect(() => parse(bad), throwsFormatException);
    }
  });
  testWidgets('Guest import describes local data before selecting a file', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: ImportPage(guest: (entries) async => entries.length),
        ),
      ),
    );
    expect(find.textContaining('Guest mode saves'), findsOneWidget);
    expect(find.text('MyAnimeList'), findsOneWidget);
    expect(find.text('AniList'), findsOneWidget);
    await tester.ensureVisible(find.text('Choose list file'));
    expect(find.text('Choose list file').hitTestable(), findsOneWidget);
  });
}

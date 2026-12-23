import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kizuna/features/notifications/presentation/pages/bulletins_page.dart';

void main() {
  testWidgets('Only official releases offer a copy action', (tester) async {
    Future<void> show(int kind, String url) => tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BulletinCard(item: {
                'kind': kind,
                'title': 'News',
                'body': 'Details',
                'url': url,
              }),
            ),
          ),
        );
    const link = 'https://github.com/Noorislam-XD/kizuna-mobile/releases/tag/v1';
    await show(4, link);
    expect(find.text('Announcement'), findsOneWidget);
    expect(find.text('Copy release link'), findsNothing);
    await show(2, 'https://example.org/');
    expect(find.text('Copy release link'), findsNothing);
    await show(2, link);
    expect(find.text('Copy release link'), findsOneWidget);
  });
}

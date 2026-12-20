import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kizuna/demo.dart';

void main() {
  testWidgets('finish a series and undo', (tester) async {
    await tester.pumpWidget(const Demo());
    expect(find.text('Cloud Garden'), findsOneWidget);
    await tester.tap(find.byTooltip('Next episode').at(1));
    await tester.pump();
    expect(find.text('Completed'), findsOneWidget);
    await tester.tap(find.byTooltip('Previous episode').at(1));
    await tester.pump();
    expect(find.text('Episode 9 of 10'), findsOneWidget);
  });

  testWidgets('progress stays bounded and resets on restart', (tester) async {
    await tester.pumpWidget(const Demo());
    await tester.tap(find.byTooltip('Previous episode').last);
    await tester.pump();
    expect(find.text('Episode 0 of 24'), findsOneWidget);
    await tester.tap(find.byTooltip('Next episode').at(1));
    await tester.pump();
    await tester.tap(find.byTooltip('Next episode').at(1));
    await tester.pump();
    expect(find.text('Completed'), findsOneWidget);
    await tester.pumpWidget(const Demo(key: ValueKey('restart')));
    expect(find.text('Episode 9 of 10'), findsOneWidget);
  });
}

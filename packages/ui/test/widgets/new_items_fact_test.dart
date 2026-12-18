import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import 'app.dart';

Widget _fact(MonitorNewItems value, {VoidCallback? onEdit}) => NewItemsFact(
  name: 'New albums',
  value: value,
  allWord: 'All new albums',
  noneWord: 'No new albums',
  newerWord: 'Only newer albums',
  explanation: 'They will not reach Wanted.',
  editLabel: 'Edit artist',
  onEdit: onEdit,
);

void main() {
  for (final (value, word) in [
    (MonitorNewItems.all, 'All new albums'),
    (MonitorNewItems.newOnes, 'Only newer albums'),
    (MonitorNewItems.unknown, 'Not read'),
  ]) {
    testWidgets('says $word without a warning for $value', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(testApp(_fact(value, onEdit: () {})));

      expect(find.text(word), findsOneWidget);
      expect(find.bySemanticsLabel('New albums: $word'), findsOneWidget);
      expect(find.byType(StateChip), findsNothing);
      expect(find.text('Edit artist'), findsNothing);
      semantics.dispose();
    });
  }

  testWidgets('warns in words, an icon and a colour for none', (tester) async {
    final semantics = tester.ensureSemantics();
    var edited = 0;
    await tester.pumpWidget(
      testApp(_fact(MonitorNewItems.none, onEdit: () => edited++)),
    );

    expect(find.text('No new albums'), findsOneWidget);
    expect(find.text('They will not reach Wanted.'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'New albums: No new albums, warning. They will not reach Wanted.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Edit artist'));
    expect(edited, 1);
    semantics.dispose();
  });

  testWidgets('has no live button without an edit', (tester) async {
    await tester.pumpWidget(testApp(_fact(MonitorNewItems.none)));

    expect(
      tester.widget<TextButton>(find.byType(TextButton)).onPressed,
      isNull,
    );
  });
}

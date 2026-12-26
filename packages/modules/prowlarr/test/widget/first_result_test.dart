import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prowlarr/prowlarr_module.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _height = 640.0;

Future<Harness> _open(
  WidgetTester tester, {
  required ThemeData theme,
  required double scale,
}) async {
  useScreenSize(tester, narrowWidth, _height);
  useTextScale(tester, scale);
  final harness = Harness();
  harness.server.routes['GET search'] = jsonAnswer(records(fixture('search')));
  final screen = ProwlarrModule().routes().single;
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: theme,
        localizationsDelegates: const [
          ProwlarrLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        home: Builder(
          builder: (context) =>
              screen.builder(context, harness.context, const {}),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).first, 'a');
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
  return harness;
}

Finder _first() => find.byType(ReleaseRow).first;

void main() {
  for (final (name, theme) in [
    ('light', ArrTheme.light()),
    ('dark', ArrTheme.dark()),
    ('true black', ArrTheme.dark(trueBlack: true)),
  ]) {
    for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
      testWidgets(
        'the first result starts on a 320 by 640 screen at $scale text in $name',
        (tester) async {
          await _open(tester, theme: theme, scale: scale);

          expect(_first(), findsOneWidget);
          final top = tester.getTopLeft(_first()).dy;
          expect(top, lessThan(_height));
          expect(find.text('Filter and select'), findsOneWidget);
          expect(find.text('Words in the title or indexer'), findsNothing);
        },
      );
    }
  }

  testWidgets('the filters open behind one button that says it is open', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, theme: ArrTheme.light(), scale: 2);
    final button = find.bySemanticsLabel('Filter and select');
    expect(
      tester.getSemantics(button).flagsCollection.isExpanded.name,
      'isFalse',
    );

    await tester.tap(find.text('Filter and select'));
    await tester.pumpAndSettle();

    expect(find.text('Words in the title or indexer'), findsOneWidget);
    expect(find.text('All protocols'), findsOneWidget);
    expect(find.text('Select results to grab several'), findsOneWidget);
    expect(
      tester.getSemantics(button).flagsCollection.isExpanded.name,
      'isTrue',
    );

    await tester.tap(find.text('Filter and select'));
    await tester.pumpAndSettle();

    expect(find.text('Words in the title or indexer'), findsNothing);
    semantics.dispose();
  });

  testWidgets('a filter in use keeps its count line while folded', (
    tester,
  ) async {
    await _open(tester, theme: ArrTheme.light(), scale: 2);
    await tester.tap(find.text('Filter and select'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Usenet'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Usenet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Filter and select'));
    await tester.pumpAndSettle();

    expect(find.textContaining(' results shown'), findsOneWidget);
  });
}

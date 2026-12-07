import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _season = ModuleRoute(
  instanceId: instanceId,
  path: 'sonarr/series/1/seasons/1',
);

Future<void> _open(WidgetTester tester, Screens screens, double scale) async {
  useScreenSize(tester, narrowWidth);
  await screens.open(
    tester,
    screens.harness.library.detailRoute(seriesRef(1)),
    textScale: scale,
  );
  await tester.tap(find.byTooltip('More actions'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Colour key'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the series menu opens a colour key that names every state '
      'with its icon and a sentence', (tester) async {
    final screens = Screens();
    await _open(tester, screens, 1.0);

    expect(find.text('Colour key'), findsOneWidget);
    const key = {
      ItemState.missing: (
        'Missing',
        'Monitored, has aired and has no file yet.',
      ),
      ItemState.downloading: (
        'Downloading',
        'At least one episode is being downloaded.',
      ),
      ItemState.downloaded: (
        'Downloaded',
        'Every monitored episode that has aired has a file.',
      ),
      ItemState.partial: (
        'Partly downloaded',
        'Some episodes have a file and some do not.',
      ),
      ItemState.needsAttention: (
        'Needs attention',
        'A download of this series failed or is blocked.',
      ),
      ItemState.unmonitored: (
        'Unmonitored',
        'Not monitored and nothing has a file. Nothing is searched for.',
      ),
      ItemState.unreleased: (
        'Unreleased',
        'Monitored and nothing has aired yet.',
      ),
    };
    expect(key.keys.toSet(), ItemState.values.toSet());
    for (final MapEntry(key: state, value: (word, sentence)) in key.entries) {
      final sheet = find.byType(BottomSheet);
      expect(
        find.descendant(of: sheet, matching: find.text(word)),
        findsOneWidget,
        reason: word,
      );
      expect(
        find.descendant(of: sheet, matching: find.text(sentence)),
        findsOneWidget,
        reason: word,
      );
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byIcon(state.stateIcon),
        ),
        findsOneWidget,
        reason: word,
      );
    }

    await tester.ensureVisible(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Colour key'), findsNothing);
  });

  testWidgets('the season screen has no menu and so no colour key', (
    tester,
  ) async {
    final screens = Screens();
    useScreenSize(tester, narrowWidth);
    await screens.open(tester, _season);
    expect(find.byTooltip('More actions'), findsNothing);
  });

  for (final (theme, mode) in [
    (ArrTheme.light(), 'light'),
    (ArrTheme.dark(), 'dark'),
    (ArrTheme.dark(trueBlack: true), 'true black'),
  ]) {
    testWidgets('the colour key is accessible at 200% text on 320 dp, $mode', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final screens = Screens()..theme = theme;
      await _open(tester, screens, largestTextScale);

      await expectAccessibleThroughout(tester, bothThemes: false, pages: 80);
      semantics.dispose();
    });
  }
}

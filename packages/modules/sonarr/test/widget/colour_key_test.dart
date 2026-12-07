import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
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
    for (final state in ItemState.values) {
      final word = switch (state) {
        ItemState.missing => 'Missing',
        ItemState.downloading => 'Downloading',
        ItemState.downloaded => 'Downloaded',
        ItemState.partial => 'Partly downloaded',
        ItemState.needsAttention => 'Needs attention',
        ItemState.unmonitored => 'Unmonitored',
        ItemState.unreleased => 'Unreleased',
      };
      expect(find.text(word), findsWidgets, reason: word);
      expect(find.byIcon(state.stateIcon), findsWidgets, reason: word);
    }
    expect(find.textContaining('A complete series is green'), findsOneWidget);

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

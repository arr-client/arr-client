import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _five = '5.0.0.3041';

const _four = '4.0.20.3014';

const _missing = 15;

const _downloaded = 13;

String _threeDaysAgo() => DateTime.now()
    .toUtc()
    .subtract(const Duration(days: 3, hours: 1))
    .toIso8601String();

Map<String, Object?> _episode(Screens screens, int id) =>
    byId(screens.server.episodes[1]!, id);

Screens _screens({
  required String version,
  int id = _missing,
  String? searched,
  bool? monitored,
  bool? below,
}) {
  final screens = Screens(version: version);
  final record = _episode(screens, id)..remove('lastSearchTime');
  if (searched != null) record['lastSearchTime'] = searched;
  if (monitored != null) record['monitored'] = monitored;
  if (below != null) {
    (record['episodeFile']! as Map<String, Object?>)['qualityCutoffNotMet'] =
        below;
  }
  return screens;
}

Future<void> _open(
  WidgetTester tester,
  Screens screens, {
  int id = _missing,
  double width = 412,
  double scale = 1,
}) {
  useScreenSize(tester, width, 900);
  return screens.open(
    tester,
    screens.harness.library.detailRoute(episodeRef(id)),
    textScale: scale,
  );
}

Finder get _line => find.byType(LastSearchedLine);

void main() {
  testWidgets(
    'a missing episode says when Sonarr last searched, with an icon',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final screens = _screens(version: _five, searched: _threeDaysAgo());
      await _open(tester, screens);

      expect(find.text('Missing'), findsOneWidget);
      expect(find.text('Last searched 3 days ago'), findsOneWidget);
      expect(find.byIcon(Icons.search), findsWidgets);
      expect(find.bySemanticsLabel('Last searched 3 days ago'), findsOneWidget);
      semantics.dispose();
    },
  );

  testWidgets(
    'a missing episode Sonarr 5 never searched for says so, in grey',
    (tester) async {
      await _open(tester, _screens(version: _five));

      expect(find.text('Never searched'), findsOneWidget);
      expect(find.byIcon(Icons.search_off), findsOneWidget);
      final text = tester.widget<Text>(find.text('Never searched'));
      final colors = Theme.of(tester.element(_line)).colorScheme;
      expect(text.style?.color, colors.onSurfaceVariant);
    },
  );

  testWidgets('a version not known to send the field says nothing', (
    tester,
  ) async {
    await _open(tester, _screens(version: _four));

    expect(find.text('Missing'), findsOneWidget);
    expect(find.textContaining('searched'), findsNothing);
    expect(find.byIcon(Icons.search_off), findsNothing);
  });

  testWidgets('a time that arrives is shown on any version', (tester) async {
    await _open(tester, _screens(version: _four, searched: _threeDaysAgo()));

    expect(find.text('Last searched 3 days ago'), findsOneWidget);
  });

  testWidgets('an episode below its cutoff shows the line', (tester) async {
    await _open(
      tester,
      _screens(
        version: _five,
        id: _downloaded,
        below: true,
        searched: _threeDaysAgo(),
      ),
      id: _downloaded,
    );

    expect(find.text('Last searched 3 days ago'), findsOneWidget);
  });

  testWidgets('a downloaded episode that meets the cutoff shows no line', (
    tester,
  ) async {
    await _open(
      tester,
      _screens(
        version: _five,
        id: _downloaded,
        below: false,
        searched: _threeDaysAgo(),
      ),
      id: _downloaded,
    );

    expect(_line, findsNothing);
  });

  testWidgets('an episode that is not monitored shows no line', (tester) async {
    await _open(tester, _screens(version: _five, monitored: false));

    expect(_line, findsNothing);
    expect(find.text('Never searched'), findsNothing);
  });

  testWidgets('a failed read says as last read with its age', (tester) async {
    final screens = _screens(version: _five, searched: _threeDaysAgo());
    await _open(tester, screens);
    await screens.back(tester);
    screens.server.goOffline();

    await _open(tester, screens);

    expect(find.textContaining('Saved data from'), findsOneWidget);
    expect(
      find.text(
        'Last searched 3 days ago, as last read less than a minute ago',
      ),
      findsOneWidget,
    );
  });

  for (final (theme, mode) in [
    (ArrTheme.light(), 'light'),
    (ArrTheme.dark(), 'dark'),
    (ArrTheme.dark(trueBlack: true), 'true black'),
  ]) {
    for (final scale in [for (var step = 4; step <= 12; step++) step / 4]) {
      testWidgets('the line fits at 320 dp, $scale x text, $mode', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final screens = _screens(version: _five, searched: _threeDaysAgo())
          ..theme = theme;
        await _open(tester, screens, width: narrowWidth, scale: scale);

        await tester.scrollUntilVisible(
          _line,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(_line, findsOneWidget);
        await expectAccessibleThroughout(tester, bothThemes: false, pages: 80);
        semantics.dispose();
      });
    }
  }
}

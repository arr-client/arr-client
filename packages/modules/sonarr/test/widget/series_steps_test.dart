import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sonarr/src/screens/series_steps.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

List<Map<String, Object?>> _ordered(Screens screens) =>
    [...screens.server.series]..sort((a, b) {
      final byTitle = '${a['sortTitle']}'.toLowerCase().compareTo(
        '${b['sortTitle']}'.toLowerCase(),
      );
      return byTitle != 0
          ? byTitle
          : (a['id']! as int).compareTo(b['id']! as int);
    });

Future<void> _open(
  WidgetTester tester,
  Screens screens,
  int id, {
  double width = 412,
  double textScale = 1,
  bool cached = true,
}) async {
  useScreenSize(tester, width, 4000);
  if (cached) await screens.harness.library.list();
  await screens.open(
    tester,
    screens.harness.library.detailRoute(seriesRef(id)),
    textScale: textScale,
  );
}

Series _series(int id, String sortTitle) => Series(
  ref: seriesRef(id),
  title: 'T$id',
  sortTitle: sortTitle,
  monitored: true,
  state: ItemState.missing,
);

void main() {
  group('the neighbours of a series', () {
    final all = [
      _series(3, 'b'),
      _series(1, 'a'),
      _series(2, 'b'),
      _series(4, 'c'),
    ];

    test('are the ones before and after it by sort title, then id', () {
      final middle = seriesNeighbours(all, seriesRef(2));

      expect(middle.previous?.ref, seriesRef(1));
      expect(middle.next?.ref, seriesRef(3));
      expect(seriesNeighbours(all, seriesRef(3)).previous?.ref, seriesRef(2));
      expect(seriesNeighbours(all, seriesRef(3)).next?.ref, seriesRef(4));
    });

    test('order mixed-case titles as the library does', () {
      final mixed = [
        _series(1, 'b'),
        _series(2, 'A'),
        _series(3, 'C'),
        _series(4, 'a'),
      ];

      expect(seriesNeighbours(mixed, seriesRef(2)).next?.ref, seriesRef(4));
      expect(seriesNeighbours(mixed, seriesRef(4)).next?.ref, seriesRef(1));
      expect(seriesNeighbours(mixed, seriesRef(1)).next?.ref, seriesRef(3));
      expect(seriesNeighbours(mixed, seriesRef(3)).previous?.ref, seriesRef(1));
    });

    test('stop at the first and the last', () {
      expect(seriesNeighbours(all, seriesRef(1)).previous, isNull);
      expect(seriesNeighbours(all, seriesRef(1)).next, isNotNull);
      expect(seriesNeighbours(all, seriesRef(4)).next, isNull);
      expect(seriesNeighbours(all, seriesRef(4)).previous, isNotNull);
    });

    test('are none for a series the list does not hold, or alone', () {
      expect(seriesNeighbours(all, seriesRef(9)).previous, isNull);
      expect(seriesNeighbours(all, seriesRef(9)).next, isNull);
      expect(seriesNeighbours([_series(1, 'a')], seriesRef(1)).next, isNull);
    });
  });

  group('the series page', () {
    testWidgets('steps to the series before and after it', (tester) async {
      final screens = Screens();
      final order = _ordered(screens);
      await _open(tester, screens, order[1]['id']! as int);

      expect(find.text('Previous series'), findsOneWidget);
      expect(find.text('Next series'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Previous series: ${order[0]['title']}'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Next series: ${order[2]['title']}'),
        findsOneWidget,
      );

      await tester.tap(find.text('Next series'));
      await tester.pumpAndSettle();

      expect(find.text('${order[2]['title']}'), findsWidgets);
      expect(
        find.bySemanticsLabel('Previous series: ${order[1]['title']}'),
        findsOneWidget,
      );
    });

    testWidgets('Previous opens the previous series and Next the next', (
      tester,
    ) async {
      final screens = Screens();
      final order = _ordered(screens);
      await _open(tester, screens, order[1]['id']! as int);

      await tester.tap(find.text('Previous series'));
      await tester.pumpAndSettle();

      expect(find.text('Previous series'), findsNothing);
      expect(
        find.bySemanticsLabel('Next series: ${order[1]['title']}'),
        findsOneWidget,
      );
      await screens.back(tester);
      await _open(tester, screens, order[1]['id']! as int);

      await tester.tap(find.text('Next series'));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel('Previous series: ${order[1]['title']}'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Next series: ${order[3]['title']}'),
        findsOneWidget,
      );
    });

    testWidgets('the first has no Previous and the last no Next', (
      tester,
    ) async {
      final screens = Screens();
      final order = _ordered(screens);
      await _open(tester, screens, order.first['id']! as int);

      expect(find.text('Previous series'), findsNothing);
      expect(find.text('Next series'), findsOneWidget);
      await screens.back(tester);
      await _open(tester, screens, order.last['id']! as int);

      expect(find.text('Previous series'), findsOneWidget);
      expect(find.text('Next series'), findsNothing);
    });

    testWidgets('shows nothing when the library is not saved', (tester) async {
      final screens = Screens();
      await _open(tester, screens, 1, cached: false);

      expect(find.text('Previous series'), findsNothing);
      expect(find.text('Next series'), findsNothing);
    });

    testWidgets('asks the server for no list to step', (tester) async {
      final screens = Screens();
      await _open(tester, screens, _ordered(screens)[1]['id']! as int);
      final before = screens.server.requests.length;

      await tester.tap(find.text('Next series'));
      await tester.pumpAndSettle();

      final added = screens.server.requests.skip(before).map((r) => r.path);
      expect(added.where((path) => path == 'series'), isEmpty);
    });

    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final scale in [largestTextScale, 3.0]) {
        testWidgets('fits 320 dp at ${scale * 100}% text in $name', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          final screens = Screens()..theme = theme;
          await _open(
            tester,
            screens,
            _ordered(screens)[1]['id']! as int,
            width: narrowWidth,
            textScale: scale,
          );

          for (
            var i = 0;
            i < 40 && find.text('Previous series').evaluate().isEmpty;
            i++
          ) {
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, -3000),
            );
            await tester.pumpAndSettle();
          }
          expect(find.text('Previous series'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await expectAccessibleThroughout(
            tester,
            bothThemes: false,
            pages: 250,
          );
          semantics.dispose();
        });
      }
    }
  });
}

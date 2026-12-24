import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../contract/support.dart';
import 'support.dart';

FakeReadarr _held() {
  final server = FakeReadarr()..holdPage();
  for (final book in server.books) {
    book['title'] = 'Title ${book['id']}';
  }
  server.series.single['title'] = 'Radch Cycle';
  (byId(server.books, 3)['statistics']!
          as Map<String, Object?>)['bookFileCount'] =
      1;
  (byId(server.books, 2)['statistics']!
          as Map<String, Object?>)['bookFileCount'] =
      0;
  byId(server.books, 2)['monitored'] = false;
  byId(server.books, 4)['releaseDate'] = '2090-01-01T00:00:00Z';
  return server;
}

void _view(WidgetTester tester, [double width = 1600, double height = 4000]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

final _vertical = find
    .byWidgetPredicate(
      (widget) => widget is Scrollable && widget.axis == Axis.vertical,
    )
    .first;

Future<Screens> _open(
  WidgetTester tester,
  FakeReadarr server, {
  Duration age = Duration.zero,
  double textScale = 1,
}) async {
  final screens = Screens(server: server);
  await ok(screens.harness.library.children(authorRef(1)));
  screens.harness.cache.age = age;
  await screens.open(
    tester,
    screens.harness.library.detailRoute(bookRef(1)),
    textScale: textScale,
  );
  return screens;
}

Finder _under(int id) => find.descendant(
  of: find.byKey(ValueKey('series-search-$id')),
  matching: find.widgetWithText(TextButton, 'Search'),
);

Finder get _any => find.byWidgetPredicate(
  (widget) => widget.key.toString().contains('series-search-'),
);

void main() {
  testWidgets('a missing book of the series can be searched from its tile, '
      'after a question', (tester) async {
    _view(tester);
    final server = _held()..command = record(commandFixtures['BookSearch']!);
    await _open(tester, server);

    for (final id in [5, 6, 8, 11]) {
      expect(_under(id), findsOneWidget, reason: '$id');
      expect(tester.getSize(_under(id)).height, greaterThanOrEqualTo(48));
    }
    for (final id in [1, 2, 3, 4]) {
      expect(_under(id), findsNothing, reason: '$id');
    }
    expect(_any, findsNWidgets(4));

    await tester.tap(_under(5));
    await tester.pumpAndSettle();
    expect(server.writes, isEmpty);
    expect(find.text('Search for Title 5?'), findsOneWidget);

    await tester.tap(find.text('Search').last);
    await tester.pumpAndSettle();

    expect(server.writes, hasLength(1));
    expect(sentBody(server.writes.single), {
      'name': 'BookSearch',
      'bookIds': [5],
    });
  });

  testWidgets('the button says which book in words for a screen reader', (
    tester,
  ) async {
    _view(tester);
    final handle = tester.ensureSemantics();
    await _open(tester, _held());

    expect(find.bySemanticsLabel('Search for Title 5'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a cancelled question sends nothing', (tester) async {
    _view(tester);
    final server = _held();
    await _open(tester, server);

    await tester.tap(_under(5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(server.writes, isEmpty);
  });

  testWidgets('no tile offers a search when the saved states are over a day '
      'old', (tester) async {
    _view(tester);
    await _open(tester, _held(), age: const Duration(hours: 25));

    expect(find.text('In your library'), findsNWidgets(7));
    expect(_any, findsNothing);
  });

  testWidgets('no tile offers a search while the page shows saved data', (
    tester,
  ) async {
    _view(tester);
    final server = _held();
    final screens = await _open(tester, server);
    expect(_any, findsNWidgets(4));
    await screens.back(tester);
    server.goOffline();
    await screens.open(tester, screens.harness.library.detailRoute(bookRef(1)));

    expect(find.textContaining('Saved data from'), findsOneWidget);
    expect(_any, findsNothing);
  });

  testWidgets('no tile offers a search while the strip shows saved data', (
    tester,
  ) async {
    _view(tester);
    final server = _held();
    await _open(tester, server);
    expect(_any, findsNWidgets(4));
    server.overrides['series'] = FakeReadarr.body('', status: 500);
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Saved data from'), findsOneWidget);
    expect(find.text('Title 5'), findsOneWidget);
    expect(_any, findsNothing);
  });

  testWidgets('no tile offers a search while only the book is saved data', (
    tester,
  ) async {
    _view(tester);
    final server = _held();
    await _open(tester, server);
    expect(_any, findsNWidgets(4));
    server.overrides['book/1'] = FakeReadarr.body('', status: 500);
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Saved data from'), findsOneWidget);
    expect(find.text('Title 5'), findsOneWidget);
    expect(_any, findsNothing);
  });

  for (final scale in [1.0, 2.0, 3.0]) {
    testWidgets('a tile with its search fits 320 dp at '
        '${(scale * 100).round()}% text', (tester) async {
      _view(tester, narrowWidth, 640);
      final semantics = tester.ensureSemantics();
      await _open(tester, _held(), textScale: scale);
      await tester.scrollUntilVisible(_under(5), 100, scrollable: _vertical);

      expect(tester.takeException(), isNull);
      final button = tester.getRect(_under(5));
      expect(button.height, greaterThanOrEqualTo(48));
      final strip = tester.getRect(
        find
            .byWidgetPredicate(
              (widget) =>
                  widget is Scrollable && widget.axis == Axis.horizontal,
            )
            .first,
      );
      expect(button.bottom, lessThanOrEqualTo(strip.bottom + 0.5));
      await expectAccessibleThroughout(
        tester,
        scrollable: _vertical,
        bothThemes: false,
        pages: 120,
      );
      semantics.dispose();
    });
  }
}

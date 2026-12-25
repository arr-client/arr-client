import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

String _title(FakeReadarr server, int id) =>
    byId(server.books, id)['title']! as String;

FakeReadarr _held({String version = recordedVersion}) {
  final server = FakeReadarr()..holdPage(version: version);
  for (final book in server.books) {
    book['title'] = 'Book ${book['id']}';
  }
  server.series.single['title'] = 'Radch Cycle';
  return server;
}

Finder _toggleOf(int id) => find.byWidgetPredicate(
  (widget) => widget is MonitorToggle && widget.label == 'Monitor Book $id',
);

void _tall(WidgetTester tester, [Size size = const Size(400, 6000)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _show(
  WidgetTester tester,
  Screens screens,
  String path, {
  double textScale = 1,
}) async {
  await screens.open(
    tester,
    ModuleRoute(instanceId: instanceId, path: path),
    textScale: textScale,
  );
}

int _reads(FakeReadarr server, String path) =>
    server.requests.where((request) => request.path == 'api/v1/$path').length;

List<String> _links(FakeReadarr server) => [
  for (final link in byId(server.books, 1)['links']! as List<Object?>)
    (link! as Map<String, Object?>)['name']! as String,
];

double _top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text).first).dy;

void main() {
  for (final version in [recordedVersion, bookshelfVersion]) {
    group('the author page of $version', () {
      late FakeReadarr server;
      late Screens screens;

      setUp(() {
        server = _held(version: version);
        screens = Screens(server: server, booksLayout: SavedLayout());
      });

      testWidgets('shows status, rating, genres, books and a link button', (
        tester,
      ) async {
        _tall(tester);
        await _show(tester, screens, 'readarr/authors/1');

        expect(find.text('Status'), findsOneWidget);
        expect(find.text('Continuing'), findsOneWidget);
        expect(find.text('4.0 out of 5 from 262,812 votes'), findsOneWidget);
        expect(find.text('Next book'), findsOneWidget);
        expect(find.text('Last book'), findsOneWidget);
        expect(find.text('Links'), findsOneWidget);
        expect(
          find.text(
            (server.authors.single['links']! as List<Object?>)
                    .cast<Map<String, Object?>>()
                    .single['name']!
                as String,
          ),
          findsOneWidget,
        );
      });

      testWidgets('lists books latest first with a switch and a search '
          'each, and asks nothing per row', (tester) async {
        _tall(tester);
        await _show(tester, screens, 'readarr/authors/1');

        expect(find.text('By release date'), findsOneWidget);
        expect(find.byType(MonitorToggle), findsNWidgets(14));
        expect(
          find.byTooltip('Search for ${_title(server, 11)}'),
          findsOneWidget,
        );
        expect(
          _top(tester, _title(server, 11)),
          lessThan(_top(tester, _title(server, 8))),
        );
        expect(_reads(server, 'series'), 0);
        expect(
          server.requests.where(
            (request) =>
                RegExp(r'api/v1/(book|bookfile|edition)/')
                    .hasMatch(request.path),
          ),
          isEmpty,
        );
      });

      testWidgets('groups books by series in series order with one read', (
        tester,
      ) async {
        _tall(tester);
        await _show(tester, screens, 'readarr/authors/1');

        await tester.tap(find.text('By series'));
        await tester.pumpAndSettle();

        expect(find.text('Radch Cycle'), findsOneWidget);
        expect(find.text('2 of 8 books on disk'), findsOneWidget);
        expect(find.text('Not in a series'), findsOneWidget);
        expect(_reads(server, 'series'), 1);
        expect(find.text('Book 0.5 of the series'), findsOneWidget);
        final order = [3, 5, 1, 2, 4];
        for (var i = 1; i < order.length; i++) {
          expect(
            _top(tester, _title(server, order[i - 1])),
            lessThan(_top(tester, _title(server, order[i]))),
          );
        }
        expect(
          _top(tester, 'Not in a series'),
          lessThan(_top(tester, _title(server, 7))),
        );
      });

      testWidgets('a book is monitored from its row with one write', (
        tester,
      ) async {
        _tall(tester);
        await _show(tester, screens, 'readarr/authors/1');

        await tester.tap(_toggleOf(11));
        await tester.pumpAndSettle();

        final write = server.writes.single;
        expect(write.path, 'api/v1/book/monitor');
        expect((write.body! as JsonBody).value, {
          'bookIds': [11],
          'monitored': false,
        });
      });

      testWidgets('a search asks first and then searches that book', (
        tester,
      ) async {
        _tall(tester);
        server.command = record(commandFixtures['BookSearch']!);
        await _show(tester, screens, 'readarr/authors/1');

        await tester.tap(find.byTooltip('Search for ${_title(server, 11)}'));
        await tester.pumpAndSettle();
        expect(server.writes, isEmpty);
        expect(find.text('Search for ${_title(server, 11)}?'), findsOneWidget);

        await tester.tap(find.text('Search').last);
        await tester.pumpAndSettle();

        final write = server.writes.single;
        expect(write.path, 'api/v1/command');
        expect((write.body! as JsonBody).value, {
          'name': 'BookSearch',
          'bookIds': [11],
        });
      });
    });
  }

  group('the author page', () {
    late FakeReadarr server;
    late Screens screens;

    setUp(() {
      server = _held();
      screens = Screens(server: server, booksLayout: SavedLayout());
    });

    testWidgets('says why the series are missing and keeps the books', (
      tester,
    ) async {
      _tall(tester);
      server.overrides['series'] = FakeReadarr.body('', status: 500);
      await _show(tester, screens, 'readarr/authors/1');

      await tester.tap(find.text('By series'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('The series could not be loaded.'),
        findsOneWidget,
      );
      expect(find.text(_title(server, 11)), findsOneWidget);

      server.overrides.remove('series');
      await tester.tap(find.text('Retry series'));
      await tester.pumpAndSettle();

      expect(find.text('2 of 8 books on disk'), findsOneWidget);
    });

    testWidgets('names an author without series', (tester) async {
      _tall(tester);
      server.series = [];
      await _show(tester, screens, 'readarr/authors/1');

      await tester.tap(find.text('By series'));
      await tester.pumpAndSettle();

      expect(
        find.text('The server lists no series for this author.'),
        findsOneWidget,
      );
      expect(find.text(_title(server, 11)), findsOneWidget);
    });

    testWidgets('a book of two series shows under both', (tester) async {
      _tall(tester);
      server.series = [
        ...server.series,
        {
          'title': 'Another Series',
          'id': 2,
          'links': [
            {'bookId': 1, 'position': '1', 'seriesPosition': 1},
          ],
        },
      ];
      await _show(tester, screens, 'readarr/authors/1');

      await tester.tap(find.text('By series'));
      await tester.pumpAndSettle();

      expect(find.text(_title(server, 1)), findsNWidgets(2));
      expect(find.text('1 of 1 book on disk'), findsOneWidget);
    });

    testWidgets('fits a small phone at twice the text size, dark too', (
      tester,
    ) async {
      _tall(tester, const Size(320, 6000));
      screens.theme = ArrTheme.dark();
      await _show(tester, screens, 'readarr/authors/1', textScale: 2);
      await tester.tap(find.text('By series'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  group('the book page', () {
    late FakeReadarr server;
    late Screens screens;

    setUp(() {
      server = _held();
      screens = Screens(server: server, booksLayout: SavedLayout());
    });

    testWidgets('shows release date, rating, pages, genres, series and a '
        'link, and the overview of the monitored edition', (tester) async {
      _tall(tester);
      await _show(tester, screens, 'readarr/books/1');

      for (final name in [
        'Release date',
        'Rating',
        'Pages',
        'Genres',
        'Links',
      ]) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.text('Series'), findsNWidgets(2));
      expect(find.text('Disambiguation'), findsNothing);
      expect(find.text('386'), findsOneWidget);
      expect(find.text('4.0 out of 5 from 99,006 votes'), findsOneWidget);
      expect(
        find.text(
          (byId(server.books, 1)['genres']! as List<Object?>).join(', '),
        ),
        findsOneWidget,
      );
      expect(find.text(_links(server)[0]), findsOneWidget);
      expect(find.text(_links(server)[1]), findsOneWidget);
      final edition = server.editions[1]!.single;
      expect(find.text(edition['overview']! as String), findsOneWidget);
    });

    testWidgets('a file shows its cutoff, date added and size', (tester) async {
      _tall(tester);
      await _show(tester, screens, 'readarr/books/1');

      expect(find.text('Quality cutoff not met'), findsOneWidget);
      expect(find.text('EPUB'), findsWidgets);
      expect(find.text('Added'), findsOneWidget);
      expect(find.text('Size'), findsOneWidget);
    });

    testWidgets('an audio file shows what the server sends about it', (
      tester,
    ) async {
      _tall(tester);
      await _show(tester, screens, 'readarr/books/2');

      expect(find.text('Quality cutoff met'), findsOneWidget);
      expect(find.text('MP3'), findsWidgets);
      expect(find.text('128 kbps'), findsOneWidget);
      expect(find.text('44.1kHz'), findsOneWidget);
      expect(find.text('2.0'), findsOneWidget);
      expect(find.text('Bit depth'), findsNothing);
    });

    testWidgets('fits a small phone at twice the text size, dark too', (
      tester,
    ) async {
      _tall(tester, const Size(320, 6000));
      screens.theme = ArrTheme.dark();
      await _show(tester, screens, 'readarr/books/2', textScale: 2);

      expect(tester.takeException(), isNull);
    });
  });
}

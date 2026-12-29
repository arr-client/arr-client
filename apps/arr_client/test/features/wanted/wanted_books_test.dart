import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../text_fits.dart';
import 'support.dart';

const _readarr = [
  WantedSort.releaseDate,
  WantedSort.title,
  WantedSort.artist,
  WantedSort.lastSearch,
];

FakeServer _books(WantedHarness wanted, String name) => wanted.server(name)
  ..controlled = true
  ..sorts = _readarr
  ..defaultOrder = const WantedQuery(sort: WantedSort.releaseDate)
  ..monitorable = const {MediaKind.book};

void main() {
  testWidgets('lists the newest release first until another order is chosen', (
    tester,
  ) async {
    final wanted = await WantedHarness.start(tester, names: ['Books']);
    final server = _books(wanted, 'Books')
      ..missing = [
        [wanted.book('Books', 1)],
      ];
    await wanted.pump(tester);

    expect(server.queries, [const WantedQuery(sort: WantedSort.releaseDate)]);
    await expectInOptions(
      tester,
      find.text('Sort: Release date, newest first'),
      findsOneWidget,
    );
    await wanted.stop(tester);
  });

  testWidgets('keeps that default beside a service with its own', (
    tester,
  ) async {
    final wanted = await WantedHarness.start(tester, names: ['Books', 'Music']);
    final books = _books(wanted, 'Books')
      ..missing = [
        [wanted.book('Books', 1)],
      ];
    final music = _books(wanted, 'Music')
      ..defaultOrder = null
      ..monitorable = const {MediaKind.album}
      ..missing = [
        [wanted.album('Music', 2)],
      ];
    await wanted.pump(tester);

    expect(books.queries, [const WantedQuery(sort: WantedSort.releaseDate)]);
    expect(music.queries, [
      const WantedQuery(sort: WantedSort.title, ascending: true),
    ]);
    await wanted.stop(tester);
  });

  testWidgets('the order by creator is by author for books', (tester) async {
    final wanted = await WantedHarness.start(tester, names: ['Books']);
    final server = _books(wanted, 'Books')
      ..missing = [
        [wanted.book('Books', 1)],
      ];
    await wanted.pump(tester);

    await openOptions(tester);
    expect(find.text('Sort: Release date, newest first'), findsOneWidget);
    expect(find.text('Author, Z to A'), findsOneWidget);
    expect(find.textContaining('Artist'), findsNothing);
    await tester.ensureVisible(find.text('Author, A to Z'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Author, A to Z'));
    await tester.pumpAndSettle();

    expect(
      server.queries.last,
      const WantedQuery(sort: WantedSort.artist, ascending: true),
    );
    await expectInOptions(
      tester,
      find.text('Sort: Author, A to Z'),
      findsOneWidget,
    );
    await wanted.stop(tester);
  });

  testWidgets('names artist or author where music and books are listed', (
    tester,
  ) async {
    final wanted = await WantedHarness.start(tester, names: ['Books', 'Music']);
    _books(wanted, 'Books').missing = [
      [wanted.book('Books', 1)],
    ];
    _books(wanted, 'Music')
      ..monitorable = const {MediaKind.album}
      ..missing = [
        [wanted.album('Music', 2)],
      ];
    await wanted.pump(tester);

    await openOptions(tester);

    expect(find.text('Artist or author, A to Z'), findsOneWidget);
    expect(find.text('Artist or author, Z to A'), findsOneWidget);
    await wanted.stop(tester);
  });

  testWidgets('a row gives the release date and the last search', (
    tester,
  ) async {
    final wanted = await WantedHarness.start(
      tester,
      names: ['Books'],
      size: const Size(400, 2000),
    );
    final now = DateTime.now().toUtc();
    _books(wanted, 'Books').missing = [
      [
        wanted.book(
          'Books',
          1,
          title: 'Piranesi',
          author: 'Susanna Clarke',
          releaseDate: DateTime(2020, 9, 15),
          lastSearchTime: now.subtract(const Duration(days: 2, hours: 1)),
        ),
        wanted.book(
          'Books',
          2,
          releaseDate: DateTime.now().add(const Duration(days: 40)),
        ),
      ],
    ];
    await wanted.pump(tester);

    expect(find.text('Susanna Clarke'), findsOneWidget);
    expect(find.text('Release: 15 Sep 2020'), findsOneWidget);
    expect(find.textContaining('Upcoming Release: '), findsOneWidget);
    expect(find.text('2020'), findsNothing);
    expect(find.text('Last searched 2 days ago'), findsOneWidget);
    expect(find.text('Never searched'), findsOneWidget);
    await wanted.stop(tester);
  });

  for (final monitored in [true, false]) {
    testWidgets('changes monitoring of the selected books, shown '
        '${monitored ? 'monitored' : 'unmonitored'}', (tester) async {
      final wanted = await WantedHarness.start(tester, names: ['Books']);
      final server = _books(wanted, 'Books')
        ..missing = [
          [
            wanted.book('Books', 1, title: 'One', monitored: monitored),
            wanted.book('Books', 2, title: 'Two', monitored: monitored),
          ],
        ];
      await wanted.pump(tester);
      if (!monitored) {
        await openOptions(tester);
        expect(find.text('Filter: Monitored'), findsOneWidget);
        await tester.ensureVisible(find.text('Unmonitored').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Unmonitored').last);
        await tester.pumpAndSettle();
      }
      await startSelecting(tester);
      await tester.tap(find.text('One'));
      await tester.tap(find.text('Two'));
      await tester.pump();
      final verb = monitored ? 'Unmonitor' : 'Monitor';

      await tester.tap(find.text('$verb selected'));
      await tester.pumpAndSettle();
      expect(find.text('$verb 2 books?'), findsOneWidget);
      expect(server.monitoring, isEmpty);
      await tester.tap(find.text('$verb 2 books'));
      await tester.pumpAndSettle();

      expect(server.monitoring, ['${verb.toLowerCase()} 1,2']);
      await wanted.stop(tester);
    });
  }

  for (final trueBlack in [false, true]) {
    testWidgets('fits 320 dp at 200% text with every control labelled'
        '${trueBlack ? ', in true black' : ''}', (tester) async {
      final semantics = tester.ensureSemantics();
      final wanted = await WantedHarness.start(
        tester,
        names: ['Books'],
        size: const Size(320, 640),
      );
      _books(wanted, 'Books').missing = [
        [
          wanted.book(
            'Books',
            1,
            title: 'A book with a very long title that has to wrap',
            author: 'An author with an equally long name to wrap',
            releaseDate: DateTime(2008, 4, 8),
          ),
        ],
      ];
      await wanted.pump(tester, textScale: 2, trueBlack: trueBlack);

      expect(tester.takeException(), isNull);
      expectTextFits(find.textContaining('very long title'));
      expectTextFits(find.textContaining('equally long name'));
      await expectAccessibleThroughout(tester);
      await openOptions(tester);
      expect(tester.takeException(), isNull);
      await expectAccessible(tester);
      semantics.dispose();
      await wanted.stop(tester);
    });
  }
}

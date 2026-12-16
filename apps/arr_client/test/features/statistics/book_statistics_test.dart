library;

import 'package:arr_client/features/statistics/book_statistics_logic.dart';
import 'package:arr_client/features/statistics/book_statistics_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import 'support.dart';

const _gib = 1024 * 1024 * 1024;

Author _writer(
  int id, {
  String title = 'Author',
  bool monitored = true,
  int? profile = 1,
  Set<int> tags = const {},
  int books = 0,
  int onDisk = 0,
  int wanted = 0,
  int size = 0,
  ItemState state = ItemState.missing,
}) => Author(
  ref: ItemRef(instanceId: 'x', kind: MediaKind.author, remoteId: id),
  title: '$title $id',
  sortTitle: '$title $id',
  monitored: monitored,
  state: state,
  qualityProfileId: profile,
  tagIds: tags,
  totalBookCount: books,
  availableBookCount: onDisk,
  bookCount: wanted,
  sizeOnDisk: size,
);

List<Author> _shelf() => [
  _writer(
    1,
    books: 30,
    onDisk: 30,
    wanted: 30,
    size: 6 * _gib,
    tags: {7},
    state: ItemState.downloaded,
  ),
  _writer(
    2,
    books: 20,
    onDisk: 10,
    wanted: 20,
    size: 2 * _gib,
    profile: 2,
    state: ItemState.partial,
  ),
  _writer(3, books: 12, wanted: 12),
  _writer(
    4,
    monitored: false,
    books: 4,
    onDisk: 4,
    wanted: 5,
    size: _gib,
    profile: null,
    state: ItemState.unmonitored,
  ),
];

void _seed(StatsHarness harness, {List<Author>? authors}) {
  harness.server.library
    ..serverOptions = const [
      ServerOption(
        kind: ServerOptionKind.qualityProfile,
        id: 1,
        label: 'eBook',
      ),
      ServerOption(
        kind: ServerOptionKind.qualityProfile,
        id: 2,
        label: 'Spoken',
      ),
      ServerOption(kind: ServerOptionKind.tag, id: 7, label: 'classics'),
    ]
    ..items = authors ?? _shelf();
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target, warnIfMissed: false);
  await tester.pumpAndSettle();
}

Finder _heading(String text) => find.descendant(
  of: find.byKey(const ValueKey('table-header')),
  matching: find.text(text),
);

void main() {
  test('counts books, not authors, and only monitored authors miss', () {
    final stats = BookStats.of(_shelf());

    expect(stats.authorCount, 4);
    expect(stats.monitoredAuthors, 3);
    expect(stats.bookCount, 66);
    expect(stats.booksOnDisk, 44);
    expect(stats.missingBooks, 22);
    expect(stats.sizeOnDisk, 9 * _gib);
    expect(stats.percentOnDisk, 66);
    expect(stats.biggest.map((row) => row.title), [
      'Author 1',
      'Author 2',
      'Author 4',
    ]);
  });

  test('an empty shelf counts nothing', () {
    final stats = BookStats.of(const []);

    expect(stats.authorCount, 0);
    expect(stats.percentOnDisk, 0);
    expect(stats.averageBookSize, 0);
  });

  test('ranks the authors by missing books, ties by title, monitored only', () {
    final library = [
      _writer(1, title: 'B', books: 10, onDisk: 5, wanted: 10),
      _writer(2, title: 'A', books: 10, onDisk: 5, wanted: 10),
      _writer(3, title: 'C', books: 9, onDisk: 0, wanted: 9),
      _writer(4, title: 'D', monitored: false, books: 50, wanted: 50),
      _writer(5, title: 'E', books: 4, onDisk: 4, wanted: 4),
      _writer(6, title: 'F'),
      _writer(7, title: 'G', books: 3, onDisk: 5, wanted: 3),
      _writer(8, title: 'H', books: 20, onDisk: 19, wanted: 20),
    ];

    final gaps = authorGaps(library);

    expect(gaps.map((gap) => gap.title), ['C 3', 'A 2', 'B 1', 'H 8']);
    expect(gaps.map((gap) => gap.missing), [9, 5, 5, 1]);
    expect(gaps.map((gap) => gap.books), [9, 10, 10, 20]);
    expect(gaps.first.ref.remoteId, 3);
  });

  test('the card keeps ten authors and the rest still count', () {
    final library = [
      for (var id = 1; id <= 12; id++) _writer(id, books: 20, wanted: id),
    ];

    final stats = BookStats.of(library);

    expect(stats.mostMissing, hasLength(10));
    expect(stats.mostMissing.first.title, 'Author 12');
    expect(stats.mostMissing.last.title, 'Author 3');
    expect(authorGaps(library), hasLength(12));
  });

  test('the gaps of every author add up to the missing books', () {
    final shelf = _shelf();
    final mixed = [
      ...shelf,
      _writer(5, books: 9, onDisk: 2, wanted: 9),
      _writer(6, monitored: false, books: 9, wanted: 9),
      _writer(7, books: 3, onDisk: 4, wanted: 3),
      _writer(8, books: 5, onDisk: 5, wanted: 5),
    ];

    for (final library in [shelf, mixed, const <Author>[]]) {
      final sum = authorGaps(library)
          .fold(0, (total, gap) => total + gap.missing);
      expect(sum, BookStats.of(library).missingBooks);
    }
    expect(BookStats.of(mixed).missingBooks, 29);
  });

  testWidgets('a book service gets the book statistics and no other reads', (
    tester,
  ) async {
    final harness = await StatsHarness.start(tester, books: true);
    _seed(harness);
    await harness.pump(tester);

    expect(find.byType(BookStatisticsScreen), findsOneWidget);
    expect(harness.server.calendarReads, 0);
    expect(harness.server.historyReads, 0);
    expect(harness.server.library.listed, 1);
    expect(find.text('Reads'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('shows the totals of the books, each as one sentence', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatsHarness.start(tester, books: true);
    _seed(harness);
    await harness.pump(tester);

    expect(find.bySemanticsLabel('Authors: 4, in the library'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Monitored: 3, 75% of all authors'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Books: 66, of all authors'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Books on disk: 44, 66% of all books'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Missing books: 22, of monitored authors'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('^Size on disk: 9.0 GiB')), findsOne);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('says what the books are made of, in words and numbers', (
    tester,
  ) async {
    final harness = await StatsHarness.start(tester, books: true);
    _seed(harness);
    await harness.pump(tester);

    expect(find.text('Books on disk and missing'), findsOneWidget);
    expect(find.text('Authors by quality profile'), findsOneWidget);
    expect(find.text('eBook'), findsOneWidget);
    expect(find.text('Spoken'), findsOneWidget);
    expect(find.text('Size by author, top ten'), findsOneWidget);
    expect(find.text('6.0 GiB (66%)'), findsOneWidget);
    expect(find.text('Authors by tag'), findsOneWidget);
    expect(find.text('classics'), findsOneWidget);
    for (final other in ['series', 'movie', 'album', 'track']) {
      expect(find.textContaining(other), findsNothing, reason: other);
    }
    await harness.stop(tester);
  });

  testWidgets('shows a chart as a table and back', (tester) async {
    final harness = await StatsHarness.start(tester, books: true);
    _seed(harness);
    await harness.pump(tester);

    final toggle = find.text('Show as table').at(3);
    await _tap(tester, toggle);

    expect(find.text('Size'), findsOneWidget);
    await _tap(tester, find.text('Show as chart'));
    expect(find.text('Show as chart'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('the book chart table counts books', (tester) async {
    final harness = await StatsHarness.start(tester, books: true);
    _seed(harness);
    await harness.pump(tester);

    await _tap(tester, find.text('Show as table').first);

    expect(_heading('Books'), findsOneWidget);
    expect(find.text('Episodes'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('each figure opens the library filtered to it', (tester) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatsHarness.start(tester, books: true);
    _seed(harness);
    await harness.pump(tester);
    final instance = harness.id;

    final cases = <String, LibraryFilters>{
      'Authors: 4, in the library': const LibraryFilters(),
      'Monitored: 3, 75% of all authors': const LibraryFilters(monitored: true),
      'Missing books: 22, of monitored authors': const LibraryFilters(
        monitored: true,
        states: {ItemState.missing, ItemState.partial},
      ),
      'Books on disk: 44, 66% of all books': const LibraryFilters(
        states: {ItemState.downloaded, ItemState.partial},
      ),
      'Open 2 authors in eBook': LibraryFilters(
        qualityProfiles: {InstanceOptionId(instance, 1)},
      ),
      'Open 1 author in classics': LibraryFilters(
        tags: {InstanceOptionId(instance, 7)},
      ),
      'Open the authors with 44 books on disk': const LibraryFilters(
        states: {ItemState.downloaded, ItemState.partial},
      ),
      'Open the authors with 22 missing books': const LibraryFilters(
        monitored: true,
        states: {ItemState.missing, ItemState.partial},
      ),
    };
    for (final MapEntry(key: label, value: filters) in cases.entries) {
      await _tap(tester, find.bySemanticsLabel(label).first);
      expect(harness.location, '/library', reason: label);
      final request = harness.requested(tester)!;
      expect(request.kind, MediaKind.author, reason: label);
      expect(request.instanceId, instance, reason: label);
      expect(request.filters, filters, reason: label);
      harness.router.go('/');
      await tester.pumpAndSettle();
    }
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('lists the authors with the most missing books and opens one', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatsHarness.start(tester, books: true);
    _seed(harness);
    harness.server.library.route = (ref) =>
        ModuleRoute(instanceId: harness.id, path: 'author/${ref.remoteId}');
    await harness.pump(tester);

    expect(find.text('Most missing'), findsOneWidget);
    expect(find.text('12 books missing'), findsOneWidget);
    expect(find.text('10 books missing'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Author 3')).dy,
      lessThan(tester.getTopLeft(find.text('Author 2').first).dy),
    );
    expect(find.byIcon(ItemState.missing.stateIcon), findsWidgets);
    expect(find.bySemanticsLabel('Open Author 3'), findsOneWidget);
    expect(find.bySemanticsLabel('Open Author 1'), findsNothing);
    expect(find.bySemanticsLabel('Open Author 4'), findsNothing);

    await _tap(tester, find.bySemanticsLabel('Open Author 2'));
    expect(find.text('author page 2'), findsOneWidget);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('the Most missing card has a table and gives each author', (
    tester,
  ) async {
    final harness = await StatsHarness.start(tester, books: true);
    _seed(harness);
    await harness.pump(tester);

    await _tap(tester, find.text('Show as table').at(1));

    expect(_heading('Missing'), findsOneWidget);
    expect(_heading('Monitored books'), findsOneWidget);
    expect(find.text('Author 3'), findsOneWidget);
    expect(find.text('Author 2'), findsWidgets);
    expect(find.text('10'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
    expect(find.text('12'), findsNWidgets(2));
    await harness.stop(tester);
  });

  testWidgets('there is no Most missing card when nothing is missing', (
    tester,
  ) async {
    final harness = await StatsHarness.start(tester, books: true);
    _seed(
      harness,
      authors: [
        _writer(1, books: 5, onDisk: 5, wanted: 5, size: _gib),
        _writer(2, monitored: false, books: 5, wanted: 5),
      ],
    );
    await harness.pump(tester);

    expect(find.text('Books on disk and missing'), findsOneWidget);
    expect(find.text('Most missing'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('says so when the library has no authors', (tester) async {
    final harness = await StatsHarness.start(tester, books: true);
    await harness.pump(tester);

    expect(
      find.text('There are no authors in this library yet.'),
      findsOneWidget,
    );
    expect(find.text('Books on disk and missing'), findsNothing);
    await harness.stop(tester);
  });

  for (final scale in [2.0, 3.0]) {
    for (final theme in ['light', 'dark', 'true black']) {
      final trueBlack = theme == 'true black';
      testWidgets('is accessible at 320 dp and ${(scale * 100).round()}% text'
          ', in $theme', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = await StatsHarness.start(
          tester,
          size: const Size(320, 640),
          books: true,
        );
        _seed(
          harness,
          authors: [
            ..._shelf(),
            _writer(
              5,
              title: 'Long Named Collective Of Writers',
              size: 7 * _gib,
              books: 40,
              wanted: 40,
            ),
          ],
        );
        if (theme != 'light') {
          tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
        }
        await harness.pump(tester, textScale: scale, trueBlack: trueBlack);

        expect(tester.takeException(), isNull);
        expect(find.text('Most missing'), findsOneWidget);
        if (theme != 'light') {
          final page = tester.element(find.byType(Scaffold).first);
          expect(Theme.of(page).brightness, Brightness.dark);
          expect(
            Theme.of(page).colorScheme.surface == const Color(0xFF000000),
            trueBlack,
          );
        }
        expectTextFits(
          find.textContaining('Long Named Collective', skipOffstage: false),
        );
        expectTextFits(
          find.textContaining('books missing', skipOffstage: false),
        );
        await expectAccessibleThroughout(tester, pages: 200);
        semantics.dispose();
        await harness.stop(tester);
      });
    }
  }
}

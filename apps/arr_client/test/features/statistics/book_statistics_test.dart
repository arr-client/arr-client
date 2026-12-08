library;

import 'package:arr_client/features/statistics/book_statistics_logic.dart';
import 'package:arr_client/features/statistics/book_statistics_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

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

    final toggle = find.text('Show as table').at(2);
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

  for (final trueBlack in [false, true]) {
    testWidgets('is accessible at 320 dp and 200% text'
        '${trueBlack ? ', in true black' : ''}', (tester) async {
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
          _writer(5, title: 'Long Named Collective Of Writers', size: 7 * _gib),
        ],
      );
      await harness.pump(tester, textScale: 2, trueBlack: trueBlack);

      expect(tester.takeException(), isNull);
      expectTextFits(
        find.textContaining('Long Named Collective', skipOffstage: false),
      );
      await expectAccessibleThroughout(tester, pages: 160);
      semantics.dispose();
      await harness.stop(tester);
    });
  }
}

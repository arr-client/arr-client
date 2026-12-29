library;

import 'dart:async';

import 'package:arr_client/features/discover/book_discover_page.dart';
import 'package:arr_client/features/search/search_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import '../home/services_strip_test.dart' show location;
import '../home/support.dart';
import 'book_discover_support.dart';

DateTime _day(int fromToday) => DateTime.utc(2026, 11, 26 + fromToday);

List<MediaImage> _art(String name) => [
  MediaImage(
    type: MediaImageType.cover,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

BookShelfLibrary _library(
  String id, {
  bool art = false,
  List<Book> extra = const [],
}) {
  Book book(
    int number, {
    int author = 1,
    String? title,
    ItemState state = ItemState.missing,
    bool monitored = true,
    bool hasFile = false,
    DateTime? released,
    String? series,
    List<String> genres = const [],
  }) => bookOf(
    number,
    instanceId: id,
    author: author,
    title: title,
    state: state,
    monitored: monitored,
    hasFile: hasFile,
    released: released,
    series: series,
    genres: genres,
    added: DateTime.utc(2026, 1, number),
    images: art ? _art('book$number') : const [],
  );
  final library = BookShelfLibrary(
    items: [
      book(
        1,
        title: 'Wayfarers One',
        hasFile: true,
        series: 'Wayfarers',
        genres: ['Fantasy'],
        released: _day(-400),
      ),
      book(
        2,
        title: 'Wayfarers Two',
        hasFile: true,
        series: 'Wayfarers',
        genres: ['Fantasy'],
        released: _day(-300),
      ),
      book(
        3,
        title: 'Wayfarers Three',
        series: 'Wayfarers',
        genres: ['Fantasy'],
        released: _day(-200),
      ),
      book(
        4,
        title: 'Wayfarers Four',
        series: 'Wayfarers',
        released: _day(-100),
      ),
      book(
        11,
        author: 2,
        title: 'Orbit One',
        hasFile: true,
        series: 'Orbit',
        genres: ['Science fiction'],
        released: _day(-500),
      ),
      book(
        12,
        author: 2,
        title: 'Orbit Two',
        state: ItemState.unmonitored,
        monitored: false,
        series: 'Orbit',
        genres: ['Science fiction'],
        released: _day(-500),
      ),
      book(21, author: 3, title: 'Gap One', hasFile: true, series: 'Gap'),
      book(31, author: 4, title: 'Loose One', hasFile: true, series: 'Loose'),
      book(32, author: 4, title: 'Loose Two', series: 'Loose'),
      book(
        41,
        author: 5,
        title: 'Fresh Ink',
        state: ItemState.unmonitored,
        monitored: false,
        released: _day(-10),
        genres: ['Horror'],
      ),
      book(
        42,
        author: 5,
        title: 'Old Ink',
        state: ItemState.unmonitored,
        monitored: false,
        released: _day(-118),
      ),
      book(43, author: 5, title: 'Watched Ink', released: _day(-6)),
      book(
        51,
        author: 6,
        title: 'Next Month',
        state: ItemState.unreleased,
        released: _day(30),
      ),
      ...extra,
    ],
  );
  library.series[1] = [
    seriesOf(1, 'Wayfarers', [
      (1, 1, '1'),
      (2, 2, '2'),
      (3, 3, '3'),
      (4, 4, '4'),
    ]),
  ];
  library.series[2] = [
    seriesOf(2, 'Orbit', [(11, 1, '1'), (12, 2, '2')]),
  ];
  library.series[3] = [
    seriesOf(3, 'Gap', [(21, 1, '1'), (99, 2, '2')]),
  ];
  library.series[4] = [
    seriesOf(4, 'Loose', [(31, 0, '1'), (32, 0, '2')]),
  ];
  return library;
}

Finder get _scrollable => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

void main() {
  testWidgets('is reached from the Readarr page and opens on the books', (
    tester,
  ) async {
    final home = await openDiscover(
      tester,
      library: _library,
      throughServicePage: true,
    );

    expect(find.byType(BookDiscoverPage), findsOneWidget);
    expect(find.text('Next in your series'), findsOneWidget);
    await finish(tester, home);
  });

  testWidgets('shows the four parts of the library', (tester) async {
    final home = await openDiscover(tester, library: _library);

    expect(find.text('Next in your series'), findsOneWidget);
    expect(find.text('New from your authors'), findsOneWidget);
    expect(find.text('By genre'), findsOneWidget);
    expect(find.text('Coming soon'), findsOneWidget);
    expect(find.text('Search to add an author or book'), findsOneWidget);
    expect(find.byType(ReadStamp), findsNothing);
    await finish(tester, home);
  });

  testWidgets('next in your series names only what the series supports', (
    tester,
  ) async {
    final home = await openDiscover(tester, library: _library);

    expect(cardOf('Wayfarers Three'), findsOneWidget);
    expect(find.text('Book 3 of Wayfarers'), findsOneWidget);
    expect(cardOf('Orbit Two'), findsOneWidget);
    expect(find.text('Book 2 of Orbit'), findsOneWidget);
    expect(cardOf('Wayfarers Four'), findsNothing);
    expect(cardOf('Loose Two'), findsNothing);
    expect(cardOf('Gap One'), findsNothing);
    await finish(tester, home);
  });

  testWidgets('says the state in words and offers Search or Monitor', (
    tester,
  ) async {
    final home = await openDiscover(tester, library: _library);

    expect(
      find.descendant(
        of: cardOf('Wayfarers Three'),
        matching: find.text('Missing'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: cardOf('Orbit Two'),
        matching: find.text('Unmonitored'),
      ),
      findsOneWidget,
    );
    expect(buttonOf('Wayfarers Three', 'Search'), findsOneWidget);
    expect(buttonOf('Orbit Two', 'Monitor'), findsOneWidget);
    expect(buttonOf('Fresh Ink', 'Monitor'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Search'), findsOneWidget);
    await finish(tester, home);
  });

  testWidgets('new from your authors keeps the unmonitored of 90 days', (
    tester,
  ) async {
    final home = await openDiscover(tester, library: _library);

    expect(cardOf('Fresh Ink'), findsOneWidget);
    expect(cardOf('Old Ink'), findsNothing);
    expect(cardOf('Watched Ink'), findsNothing);
    expect(
      find.text('Released in the last 90 days and not monitored yet.'),
      findsOneWidget,
    );
    await finish(tester, home);
  });

  testWidgets('coming soon lists the next releases of the library', (
    tester,
  ) async {
    final home = await openDiscover(tester, library: _library);

    expect(cardOf('Next Month'), findsOneWidget);
    expect(
      find.descendant(
        of: cardOf('Next Month'),
        matching: find.text('Unreleased'),
      ),
      findsOneWidget,
    );
    await finish(tester, home);
  });

  testWidgets('Search sends the book of its own card, once', (tester) async {
    final home = await openDiscover(tester, library: _library);
    final server = home.server('Books');

    await tester.tap(buttonOf('Wayfarers Three', 'Search'));
    await tester.pumpAndSettle();

    expect(server.searches, [
      [3],
    ]);
    await finish(tester, home);
  });

  testWidgets('Monitor monitors that book and it leaves the row', (
    tester,
  ) async {
    late BookShelfLibrary library;
    final home = await openDiscover(
      tester,
      library: (id) {
        library = _library(id);
        library.onMonitor = (ref) {
          library.items = [
            for (final item in library.items)
              if (item.ref == ref)
                bookOf(
                  ref.remoteId,
                  instanceId: id,
                  author: 5,
                  title: 'Fresh Ink',
                  released: _day(-10),
                )
              else
                item,
          ];
        };
        return library;
      },
    );

    await tester.tap(buttonOf('Fresh Ink', 'Monitor'));
    await tester.pumpAndSettle();

    expect(library.monitored.map((ref) => ref.remoteId), [41]);
    expect(find.text('Fresh Ink is now monitored'), findsOneWidget);
    expect(cardOf('Fresh Ink'), findsNothing);
    expect(find.text('New from your authors'), findsNothing);
    await finish(tester, home);
  });

  testWidgets('a card opens its book', (tester) async {
    final home = await openDiscover(tester, library: _library);

    await tester.tap(cardOf('Wayfarers Three'));
    await tester.pumpAndSettle();

    expect(location(tester), contains('/3'));
    await finish(tester, home);
  });

  testWidgets('a chosen genre is announced as expanded and a gone one closes', (
    tester,
  ) async {
    late BookShelfLibrary library;
    final semantics = tester.ensureSemantics();
    final home = await openDiscover(
      tester,
      library: (id) => library = _library(id),
    );

    expect(
      tester.getSemantics(find.text('Fantasy, 3')),
      allOf(
        isSemantics(hasExpandedState: true),
        isNot(isSemantics(isExpanded: true)),
      ),
    );
    await tester.tap(find.text('Fantasy, 3'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text('Fantasy, 3')),
      isSemantics(hasExpandedState: true, isExpanded: true),
    );
    expect(find.text('Fantasy, 3 books'), findsOneWidget);

    library.items = [
      for (final item in library.items)
        if (item is Book && !item.genres.contains('Fantasy')) item,
    ];
    await tester.drag(_scrollable, const Offset(0, 500));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Fantasy'), findsNothing);
    expect(find.text('Next in your series'), findsOneWidget);

    final removed = library.items;
    library.items = [
      ...removed,
      bookOf(
        400,
        instanceId: removed.first.ref.instanceId,
        author: 8,
        title: 'Fantasy Returns',
        genres: ['Fantasy'],
      ),
    ];
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.text('Fantasy, 1'), findsOneWidget);
    expect(find.text('Fantasy, 1 books'), findsNothing);
    expect(find.text('Fantasy, 1 book'), findsNothing);
    expect(
      tester.getSemantics(find.text('Fantasy, 1')),
      isSemantics(hasExpandedState: true, isExpanded: false),
    );
    semantics.dispose();
    await finish(tester, home);
  });

  testWidgets('a genre chip opens a grid and a second tap closes it', (
    tester,
  ) async {
    final home = await openDiscover(tester, library: _library);

    expect(find.text('Fantasy, 3'), findsOneWidget);
    await tester.tap(find.text('Fantasy, 3'));
    await tester.pumpAndSettle();

    expect(find.text('Fantasy, 3 books'), findsOneWidget);
    expect(cardOf('Wayfarers One'), findsOneWidget);
    expect(cardOf('Wayfarers Three'), findsOneWidget);
    expect(cardOf('Fresh Ink'), findsNothing);
    expect(find.text('Next in your series'), findsNothing);

    await tester.tap(find.text('Fantasy, 3'));
    await tester.pumpAndSettle();

    expect(find.text('Next in your series'), findsOneWidget);
    expect(find.text('Fantasy, 3 books'), findsNothing);
    await finish(tester, home);
  });

  testWidgets('leaves out an empty row and says so when all are empty', (
    tester,
  ) async {
    final home = await openDiscover(
      tester,
      library: (id) => BookShelfLibrary(
        items: [
          bookOf(
            1,
            instanceId: id,
            title: 'Only',
            hasFile: true,
            released: _day(-400),
          ),
        ],
      ),
    );

    expect(find.text('Next in your series'), findsNothing);
    expect(find.text('New from your authors'), findsNothing);
    expect(find.text('Coming soon'), findsNothing);
    expect(find.text('By genre'), findsNothing);
    expect(find.textContaining('Nothing to suggest yet'), findsOneWidget);
    await finish(tester, home);
  });

  testWidgets('a row appears alone when only it has books', (tester) async {
    final home = await openDiscover(
      tester,
      library: (id) => BookShelfLibrary(
        items: [
          bookOf(
            1,
            instanceId: id,
            title: 'Soon',
            state: ItemState.unreleased,
            released: _day(5),
          ),
        ],
      ),
    );

    expect(find.text('Coming soon'), findsOneWidget);
    expect(find.text('Next in your series'), findsNothing);
    expect(find.text('New from your authors'), findsNothing);
    expect(find.textContaining('Nothing to suggest yet'), findsNothing);
    await finish(tester, home);
  });

  group('the read of the books', () {
    testWidgets('shows a loading placeholder while it is read', (tester) async {
      final gate = Completer<void>();
      final semantics = tester.ensureSemantics();
      final home = await HomeHarness.start(
        tester,
        now: DateTime(2026, 11, 26, 12),
        names: const ['Books'],
        category: ModuleCategory.books,
        itemKind: MediaKind.book,
        offers: offers,
      );
      final library = _library(home.ids['Books']!)..gate = gate;
      home.server('Books').library = library;
      await home.pump(tester);
      unawaited(
        routerOf(tester).push<void>('/service/${home.ids['Books']}/discover'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.bySemanticsLabel('Reading your books'), findsWidgets);
      expect(find.byType(PosterCard), findsNothing);
      expect(find.text('Next in your series'), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();

      expect(find.byType(PosterCard), findsWidgets);
      semantics.dispose();
      await finish(tester, home);
    });

    testWidgets('says it failed, with Retry that reads again', (tester) async {
      late BookShelfLibrary library;
      final home = await openDiscover(
        tester,
        library: (id) {
          library = _library(id)..failure = const Unreachable();
          return library;
        },
      );

      expect(
        find.text(
          'Your books could not be read, so there is nothing to suggest.',
        ),
        findsOneWidget,
      );
      expect(find.byType(PosterCard), findsNothing);
      final reads = library.listed;

      library.failure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(library.listed, reads + 1);
      expect(find.text('Next in your series'), findsOneWidget);
      await finish(tester, home);
    });

    testWidgets('keeps the saved books with a stamp and Retry when it fails', (
      tester,
    ) async {
      late BookShelfLibrary library;
      final home = await openDiscover(
        tester,
        library: (id) {
          library = _library(id);
          library
            ..cached = Cached([
              ...library.items,
            ], fetchedAt: DateTime.utc(2026, 11, 24, 8, 30))
            ..failure = const Unreachable();
          return library;
        },
      );

      expect(find.byType(ReadStamp), findsWidgets);
      expect(find.textContaining('Read at'), findsWidgets);
      expect(find.textContaining('may be old'), findsOneWidget);
      expect(cardOf('Wayfarers Three'), findsOneWidget);

      library.failure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.byType(ReadStamp), findsNothing);
      expect(find.textContaining('may be old'), findsNothing);
      await finish(tester, home);
    });

    testWidgets('a saved copy cannot Search or Monitor and says why', (
      tester,
    ) async {
      late BookShelfLibrary library;
      final home = await openDiscover(
        tester,
        library: (id) {
          library = _library(id);
          library
            ..cached = Cached([
              ...library.items,
            ], fetchedAt: DateTime.utc(2026, 11, 24, 8, 30))
            ..failure = const Unreachable();
          return library;
        },
      );

      expect(find.textContaining('Search and Monitor are off'), findsOneWidget);
      for (final button in [
        buttonOf('Wayfarers Three', 'Search'),
        buttonOf('Orbit Two', 'Monitor'),
        buttonOf('Fresh Ink', 'Monitor'),
      ]) {
        expect(tester.widget<TextButton>(button).onPressed, isNull);
      }

      library.failure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Search and Monitor are off'), findsNothing);
      expect(
        tester
            .widget<TextButton>(buttonOf('Wayfarers Three', 'Search'))
            .onPressed,
        isNotNull,
      );
      await finish(tester, home);
    });
  });

  group('an answer that may or may not have arrived', () {
    testWidgets('Monitor reads the books again', (tester) async {
      late BookShelfLibrary library;
      final home = await openDiscover(
        tester,
        library: (id) {
          library = _library(id)..monitorFailure = const OutcomeUnknown();
          return library;
        },
      );
      final reads = library.listed;

      await tester.tap(buttonOf('Fresh Ink', 'Monitor'));
      await tester.pumpAndSettle();

      expect(library.monitored, hasLength(1));
      expect(library.listed, greaterThan(reads));
      await finish(tester, home);
    });

    testWidgets('Search reads the books again', (tester) async {
      late BookShelfLibrary library;
      final home = await openDiscover(
        tester,
        library: (id) => library = _library(id),
      );
      home.server('Books').searchAnswer = const Err(OutcomeUnknown());
      final reads = library.listed;

      await tester.tap(buttonOf('Wayfarers Three', 'Search'));
      await tester.pumpAndSettle();

      expect(home.server('Books').searches, [
        [3],
      ]);
      expect(library.listed, greaterThan(reads));
      await finish(tester, home);
    });
  });

  group('the series that are read', () {
    BookShelfLibrary many(String id) {
      final library = BookShelfLibrary(
        items: [
          for (var i = 1; i <= 14; i++)
            bookOf(
              i * 10,
              instanceId: id,
              author: i,
              title: 'Seen $i',
              hasFile: true,
              series: 'Series $i',
              added: DateTime.utc(2026, 1, i),
            ),
          for (var i = 1; i <= 14; i++)
            bookOf(
              i * 10 + 1,
              instanceId: id,
              author: i,
              title: 'After $i',
              series: 'Series $i',
              added: DateTime.utc(2026, 1, i),
            ),
        ],
      );
      for (var i = 1; i <= 14; i++) {
        library.series[i] = [
          seriesOf(i, 'Series $i', [(i * 10, 1, '1'), (i * 10 + 1, 2, '2')]),
        ];
      }
      return library;
    }

    testWidgets('are twelve authors at most, and the window is said', (
      tester,
    ) async {
      late BookShelfLibrary library;
      final home = await openDiscover(
        tester,
        library: (id) => library = many(id),
      );

      expect(library.seriesReads, hasLength(12));
      expect(library.seriesReads.toSet(), {for (var i = 3; i <= 14; i++) i});
      expect(
        find.text(
          'Next in your series looks at the 12 authors whose books you '
          'added most recently, of 14 with a series.',
        ),
        findsOneWidget,
      );
      expect(cardOf('After 14'), findsOneWidget);
      expect(cardOf('After 1'), findsNothing);
      await finish(tester, home);
    });

    testWidgets('say when one could not be read, keep the others, retry', (
      tester,
    ) async {
      late BookShelfLibrary library;
      final home = await openDiscover(
        tester,
        library: (id) {
          library = _library(id)..seriesFailures.add(2);
          return library;
        },
      );

      expect(cardOf('Wayfarers Three'), findsOneWidget);
      expect(cardOf('Orbit Two'), findsNothing);
      expect(
        find.textContaining('The series of one author could not be read'),
        findsOneWidget,
      );
      final reads = library.seriesReads.length;

      library.seriesFailures.clear();
      await tester.tap(find.widgetWithText(TextButton, 'Retry'));
      await tester.pumpAndSettle();

      expect(library.seriesReads.length, greaterThan(reads));
      expect(cardOf('Orbit Two'), findsOneWidget);
      expect(find.textContaining('could not be read'), findsNothing);
      await finish(tester, home);
    });

    testWidgets('are not read for an author with no series book on disk', (
      tester,
    ) async {
      late BookShelfLibrary library;
      final home = await openDiscover(
        tester,
        library: (id) => library = _library(id),
      );

      expect(library.seriesReads.toSet(), {1, 2, 3, 4});
      await finish(tester, home);
    });
  });

  group('the search field', () {
    testWidgets('opens the search that adds with the typed words', (
      tester,
    ) async {
      final home = await openDiscover(tester, library: _library);

      await tester.enterText(find.byType(TextField), '  Dune  ');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(location(tester), '/search');
      expect(
        find.byType(BookDiscoverPage, skipOffstage: false),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(SearchScreen),
          matching: find.text('Dune'),
        ),
        findsOneWidget,
      );
      await finish(tester, home);
    });

    testWidgets('does nothing for an empty term', (tester) async {
      final home = await openDiscover(tester, library: _library);

      await tester.tap(find.byTooltip('Search'));
      await tester.pumpAndSettle();

      expect(find.byType(BookDiscoverPage), findsOneWidget);
      await finish(tester, home);
    });
  });

  group('artwork', () {
    testWidgets('each cover asks for its own picture', (tester) async {
      final spy = ArtworkSpy();
      final home = await openDiscover(
        tester,
        spy: spy,
        library: (id) => _library(id, art: true),
      );

      expect(
        spy.served,
        containsAll([
          Uri.parse('https://images.invalid/book3.jpg'),
          Uri.parse('https://images.invalid/book41.jpg'),
        ]),
      );
      await finish(tester, home);
    });

    testWidgets('off, shows the typographic tile and asks for nothing', (
      tester,
    ) async {
      final spy = ArtworkSpy();
      final home = await openDiscover(
        tester,
        spy: spy,
        artwork: false,
        library: (id) => _library(id, art: true),
      );

      expect(cardOf('Wayfarers Three'), findsOneWidget);
      expect(spy.served, isEmpty);
      expect(find.byType(Image), findsNothing);
      await finish(tester, home);
    });
  });

  group('laziness', () {
    testWidgets('a row of twenty builds only what is near', (tester) async {
      final home = await openDiscover(
        tester,
        size: const Size(400, 900),
        library: (id) => _library(
          id,
          extra: [
            for (var i = 100; i < 160; i++)
              bookOf(
                i,
                instanceId: id,
                author: 7,
                title: 'Spare $i',
                state: ItemState.unmonitored,
                monitored: false,
                released: _day(-(i - 90)),
              ),
          ],
        ),
      );

      final spare = find.byWidgetPredicate(
        (widget) => widget is PosterCard && widget.title.startsWith('Spare'),
        skipOffstage: false,
      );
      expect(spare, findsWidgets);
      expect(spare.evaluate().length, lessThan(20));
      await finish(tester, home);
    });

    testWidgets('a grid of sixty builds only what is near', (tester) async {
      final home = await openDiscover(
        tester,
        size: const Size(400, 900),
        library: (id) => _library(
          id,
          extra: [
            for (var i = 100; i < 160; i++)
              bookOf(
                i,
                instanceId: id,
                author: 7,
                title: 'Epic $i',
                genres: ['Epic'],
                released: _day(-1000 - i),
              ),
          ],
        ),
      );

      await tester.scrollUntilVisible(
        find.text('Epic, 60'),
        200,
        scrollable: _scrollable,
      );
      await tester.drag(_scrollable, const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Epic, 60'));
      await tester.pumpAndSettle();
      await tester.drag(_scrollable, const Offset(0, 5000));
      await tester.pumpAndSettle();

      expect(find.text('Epic, 60 books'), findsOneWidget);
      final epic = find.byWidgetPredicate(
        (widget) => widget is PosterCard && widget.title.startsWith('Epic'),
        skipOffstage: false,
      );
      expect(epic.evaluate().length, greaterThan(0));
      expect(epic.evaluate().length, lessThan(30));
      await finish(tester, home);
    });
  });

  group('touch targets', () {
    testWidgets('are 48 dp on every button and chip', (tester) async {
      final home = await openDiscover(
        tester,
        size: const Size(320, 1600),
        library: _library,
      );

      for (final finder in [
        buttonOf('Wayfarers Three', 'Search'),
        buttonOf('Orbit Two', 'Monitor'),
        find.byType(ChoiceChip),
        find.byTooltip('Search'),
      ]) {
        for (final element in finder.evaluate()) {
          final size = tester.getSize(
            find.byElementPredicate((e) => e == element),
          );
          expect(size.height, greaterThanOrEqualTo(48), reason: '$finder');
          expect(size.width, greaterThanOrEqualTo(48), reason: '$finder');
        }
      }
      await finish(tester, home);
    });
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('fits 320 dp from 100% to 300% text and is accessible, '
        '$name', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      final home = await openDiscover(
        tester,
        size: const Size(320, 14000),
        trueBlack: black,
        library: (id) => _library(
          id,
          extra: [
            bookOf(
              300,
              instanceId: id,
              author: 8,
              title: 'A Very Long Title That Must Wrap Onto Several Lines',
              state: ItemState.unmonitored,
              monitored: false,
              released: _day(-3),
              genres: ['A Very Long Genre Name That Must Wrap'],
            ),
          ],
        ),
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(
          find.textContaining('A Very Long Title', skipOffstage: false),
        );
        expectTextFits(find.text('Next in your series'));
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable);
      semantics.dispose();
      await finish(tester, home);
    });

    testWidgets('the saved copy line fits 320 dp from 100% to 300% text, '
        '$name', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      final home = await openDiscover(
        tester,
        size: const Size(320, 14000),
        trueBlack: black,
        library: (id) {
          final library = _library(id);
          library
            ..cached = Cached([
              ...library.items,
            ], fetchedAt: DateTime.utc(2026, 11, 24, 8, 30))
            ..failure = const Unreachable();
          return library;
        },
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        final line = find.textContaining('Search and Monitor are off');
        expect(line, findsOneWidget);
        expectTextFits(line);
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable);
      semantics.dispose();
      await finish(tester, home);
    });
  }
}

library;

import 'package:arr_client/features/artwork/row_thumbnail.dart';
import 'package:arr_client/features/home/dashboard/dashboard_card.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import '../activity/queue/support.dart' show entry;
import 'services_strip_test.dart' show location, noon, tapTile;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.wanted,
  CapabilityKind.library,
  CapabilityKind.lookup,
  CapabilityKind.history,
};

const _long = 'Long Named Writer - A Very Long Book Title';

List<MediaImage> _cover(String name) => _covers[name] ??= [
  MediaImage(
    type: MediaImageType.cover,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

final _covers = <String, List<MediaImage>>{};

Future<void> _settleArtwork(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
}

Future<HomeHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3600),
  double textScale = 1,
  bool trueBlack = false,
  bool artwork = true,
  ArtworkSpy? spy,
  void Function(HomeHarness home)? seed,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    names: const ['Books'],
    size: size,
    category: ModuleCategory.books,
    itemKind: MediaKind.book,
    offers: _offers,
  );
  seed?.call(home);
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(
    tester,
    textScale: textScale,
    trueBlack: trueBlack,
    overrides: [?spy?.override],
  );
  await tapTile(tester, 'Books');
  await tester.pumpAndSettle();
  await openServiceDetails(tester);
  return home;
}

const _valperga = 'Mary Shelley - Valperga';

const _emma = 'Jane Austen - Emma';

Finder _card(String title) => find.byWidgetPredicate(
  (widget) => widget is PosterCard && widget.title == title,
);

Finder _added(String title) => railCard('Recently added', title);

Finder _soon(String title) => railCard('Coming soon', title);

Finder _thisWeek(String title) => railCard('Coming this week', title);

Finder _section(String heading) =>
    find.ancestor(of: find.text(heading), matching: find.byType(Column)).first;

void _expectCount(String heading, String word, String count) => expect(
  find.descendant(
    of: find.descendant(
      of: _section(heading),
      matching: find.widgetWithText(MergeSemantics, word),
    ),
    matching: find.text(count),
  ),
  findsOneWidget,
  reason: '$heading $word',
);

Finder _scrollable() => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

void _seed(HomeHarness home) {
  home
    ..premiere(
      'Books',
      'Mary Shelley - Valperga',
      DateTime(2026, 11, 28),
      kind: CalendarDateKind.releaseDate,
      state: ItemState.unreleased,
    )
    ..premiere(
      'Books',
      'Bram Stoker - Dracula',
      DateTime(2026, 11, 25),
      id: 2,
      kind: CalendarDateKind.releaseDate,
    )
    ..imported('Books', 'Jane Austen - Emma', DateTime(2026, 11, 26, 8))
    ..author(
      'Books',
      'Mary Shelley',
      state: ItemState.downloaded,
      books: 5,
      onDisk: 3,
      wanted: 3,
      size: 2 * 1024 * 1024 * 1024,
    )
    ..author(
      'Books',
      'Bram Stoker',
      id: 2,
      state: ItemState.partial,
      books: 6,
      onDisk: 1,
      wanted: 4,
    )
    ..author(
      'Books',
      'Unwatched',
      id: 3,
      state: ItemState.unmonitored,
      monitored: false,
      books: 2,
      wanted: 2,
    );
  home.server('Books').queue.items = [
    entry(1, 'Download.One'),
    entry(
      2,
      'Blocked.Book.EPUB',
      status: QueueStatus.completed,
      trackedState: TrackedState.importBlocked,
      severity: QueueSeverity.warning,
    ),
  ];
}

void main() {
  testWidgets(
    'a Readarr page has the blocks of the other pages in book words',
    (tester) async {
      final home = await _open(tester, seed: _seed);

      expect(location(tester), '/service/${home.ids['Books']}');
      for (final heading in [
        'Recently added',
        'Coming soon',
        'Downloading now',
        'This week',
        'Your books',
      ]) {
        expect(find.text(heading), findsWidgets, reason: heading);
      }
      expect(find.text('Needs attention'), findsNothing);
      expect(find.text('Upcoming books'), findsNothing);
      for (final other in ['movie', 'episode', 'album', 'artist']) {
        expect(find.textContaining(other), findsNothing, reason: other);
      }
      expect(_soon(_valperga), findsOneWidget);
      expect(_thisWeek(_valperga), findsOneWidget);
      expect(_card(_valperga), findsNWidgets(2));
      expect(_added(_emma), findsOneWidget);
      expect(_card(_emma), findsOneWidget);
      expect(find.text('Missing books'), findsWidgets);
      await home.stop(tester);
    },
  );

  testWidgets('the coming and new books show their own cover', (tester) async {
    final home = await _open(
      tester,
      seed: (home) => home
        ..premiere(
          'Books',
          'Mary Shelley - Valperga',
          DateTime(2026, 11, 28),
          kind: CalendarDateKind.releaseDate,
          images: _cover('valperga'),
        )
        ..imported(
          'Books',
          'Jane Austen - Emma',
          DateTime(2026, 11, 26, 8),
          id: 2,
          images: _cover('emma'),
        ),
    );

    for (final (title, name, card) in [
      (_valperga, 'valperga', _soon(_valperga)),
      (_valperga, 'valperga', _thisWeek(_valperga)),
      (_emma, 'emma', _added(_emma)),
    ]) {
      final cover = tester.widget<PosterCard>(card);
      expect(cover.kind, MediaKind.book, reason: title);
      expect(cover.images, _cover(name), reason: title);
    }
    await _settleArtwork(tester);
    await home.stop(tester);
  });

  testWidgets('a download of a book shows its name and cover', (tester) async {
    final images = _cover('dracula');
    final home = await _open(
      tester,
      seed: (home) => home.server('Books').queue.items = [
        entry(
          1,
          'Release.Name.EPUB',
          book: QueueBook(
            title: 'Dracula',
            author: 'Bram Stoker',
            images: images,
          ),
        ),
      ],
    );

    final card = find.widgetWithText(StateCard, 'Bram Stoker - Dracula');
    expect(card, findsOneWidget);
    expect(find.text('Release.Name.EPUB'), findsNothing);
    final cover = tester.widget<PosterThumbnail>(
      find.descendant(of: card, matching: find.byType(PosterThumbnail)),
    );
    expect(cover.kind, MediaKind.book);
    expect(cover.images, images);
    await _settleArtwork(tester);
    await home.stop(tester);
  });

  testWidgets('counts the books with a word beside each number', (
    tester,
  ) async {
    final home = await _open(tester, seed: _seed);

    _expectCount('Your books', 'Authors', '3');
    _expectCount('Your books', 'Monitored', '2');
    _expectCount('Your books', 'Books', '13');
    _expectCount('Your books', 'Books on disk', '4');
    _expectCount('Your books', 'Missing books', '3');
    expect(find.text('2.0 GiB in all'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a stuck download is not on the page', (tester) async {
    final home = await _open(
      tester,
      seed: (home) {
        _seed(home);
        home.server('Books').issues = [
          const HealthIssue(
            source: 'IndexerCheck',
            message: 'No indexers',
            level: HealthLevel.error,
          ),
        ];
      },
    );

    expect(find.text('Needs attention'), findsNothing);
    expect(find.text('Blocked.Book.EPUB'), findsNothing);
    expect(find.textContaining('errors reported'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('the covers open their book and See all opens the library', (
    tester,
  ) async {
    final home = await _open(tester, seed: _seed);

    await tester.tap(_added(_emma));
    await tester.pumpAndSettle();
    expect(location(tester), '/instances/${home.ids['Books']}/item');
    await home.stop(tester);
  });

  testWidgets('See all of Recently added opens the library', (tester) async {
    final home = await _open(tester, seed: _seed);

    final seeAll = inRail('Recently added', find.text('See all'));
    await tester.scrollUntilVisible(seeAll, -200, scrollable: _scrollable());
    await tester.tap(seeAll);
    await tester.pumpAndSettle();
    expect(location(tester), '/library');
    await home.stop(tester);
  });

  testWidgets('a rail with nothing in it is left out', (tester) async {
    final home = await _open(tester);

    expect(find.text('Recently added'), findsNothing);
    expect(find.text('Coming soon'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('books arrived long ago are not on the rail', (tester) async {
    final home = await _open(
      tester,
      seed: (home) => home
        ..imported('Books', 'New Book', DateTime(2026, 11, 20))
        ..imported('Books', 'Old Book', DateTime(2026, 10, 1), id: 2),
    );

    expect(_added('New Book'), findsOneWidget);
    expect(find.text('Old Book'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('builds only the covers near the screen', (tester) async {
    final home = await _open(
      tester,
      size: const Size(320, 3600),
      seed: (home) {
        for (var i = 1; i <= 20; i++) {
          home.imported(
            'Books',
            'Book $i',
            DateTime(2026, 11, 26, 11).subtract(Duration(minutes: i)),
            id: i,
          );
        }
      },
    );

    final built = pageCards();
    expect(built, findsWidgets);
    expect(built.evaluate().length, lessThan(20));
    expect(find.text('Book 20', skipOffstage: false), findsNothing);
    await home.stop(tester);
  });

  testWidgets('with artwork off a typographic tile shows and nothing is asked '
      'for', (tester) async {
    final spy = ArtworkSpy();
    final home = await _open(
      tester,
      spy: spy,
      artwork: false,
      seed: (home) => home
        ..premiere(
          'Books',
          'Mary Shelley - Valperga',
          DateTime(2026, 11, 28),
          kind: CalendarDateKind.releaseDate,
          images: _cover('valperga'),
        )
        ..imported(
          'Books',
          'Jane Austen - Emma',
          DateTime(2026, 11, 26, 8),
          id: 2,
          images: _cover('emma'),
        ),
    );

    expect(spy.served, isEmpty);
    expect(find.byType(Image), findsNothing);
    expect(_soon(_valperga), findsOneWidget);
    expect(_thisWeek(_valperga), findsOneWidget);
    expect(_added(_emma), findsOneWidget);
    expect(find.byType(PosterCard), findsNWidgets(3));
    expect(find.text('Jane Austen - Emma'), findsWidgets);
    expect(find.text('Downloaded'), findsWidgets);
    await home.stop(tester);
  });

  testWidgets('a stale rail says when it was read and why', (tester) async {
    final home = await _open(
      tester,
      seed: (home) {
        _seed(home);
        home.server('Books')
          ..importCoverage = ImportCoverage.interrupted
          ..importInterruption = const Unreachable();
      },
    );

    expect(find.textContaining('Read at'), findsOneWidget);
    expect(find.bySemanticsLabel('Retry Books'), findsWidgets);
    expect(_added(_emma), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a rail that could not be read says so and can be retried', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) => home.server('Books').failure = const Unreachable(),
    );

    expect(find.bySemanticsLabel('Retry Books'), findsWidgets);
    expect(find.byType(PosterCard), findsNothing);
    await home.stop(tester);
  });

  testWidgets('shows the download with its progress', (tester) async {
    final home = await _open(tester, seed: _seed);

    expect(find.text('Download.One'), findsWidgets);
    expect(find.byType(LinearProgressIndicator), findsWidgets);
    await home.stop(tester);
  });

  testWidgets('the Statistics shortcut opens the book statistics', (
    tester,
  ) async {
    final home = await _open(tester, seed: _seed);
    await openServiceMore(tester);
    final shortcut = find.widgetWithText(ListTile, 'Statistics');
    await tester.tap(shortcut);
    await tester.pumpAndSettle();

    expect(location(tester), '/services/${home.ids['Books']}/statistics');
    expect(find.text('Books on disk and missing'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('says that nothing comes out, and nothing is new', (
    tester,
  ) async {
    final home = await _open(tester);

    expect(find.text('Nothing is in the queue.'), findsOneWidget);
    expect(find.text('No release has come out this week yet.'), findsOneWidget);
    await home.stop(tester);
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('is accessible at 320dp and ${scale * 100}% text, $name', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        tester.platformDispatcher.platformBrightnessTestValue = dark
            ? Brightness.dark
            : Brightness.light;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        final semantics = tester.ensureSemantics();
        final home = await _open(
          tester,
          size: const Size(320, 568),
          textScale: scale,
          trueBlack: black,
          seed: (home) {
            _seed(home);
            home.premiere(
              'Books',
              _long,
              DateTime(2026, 11, 27),
              id: 9,
              kind: CalendarDateKind.releaseDate,
              state: ItemState.unreleased,
            );
          },
        );

        expect(tester.takeException(), isNull);
        expectTextFits(
          find.textContaining('Long Named Writer', skipOffstage: false),
        );
        await expectAccessibleThroughout(
          tester,
          scrollable: _scrollable(),
          pages: 80,
        );
        semantics.dispose();
        await home.stop(tester);
      });
    }
  }
}

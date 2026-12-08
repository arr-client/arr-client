library;

import 'package:arr_client/features/artwork/row_thumbnail.dart';
import 'package:arr_client/features/home/dashboard/dashboard_card.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../text_fits.dart';
import '../activity/queue/support.dart' show entry;
import 'service_tiles_test.dart' show location, noon, tile;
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
  await home.pump(
    tester,
    overview: false,
    textScale: textScale,
    trueBlack: trueBlack,
  );
  await tester.tap(tile('Books').first);
  await tester.pumpAndSettle();
  return home;
}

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
        'Needs attention',
        'Upcoming books',
        'Downloading now',
        'Recently added',
        'This week',
        'Your books',
      ]) {
        expect(find.text(heading), findsWidgets, reason: heading);
      }
      for (final other in ['movie', 'episode', 'album', 'artist']) {
        expect(find.textContaining(other), findsNothing, reason: other);
      }
      expect(find.text('Mary Shelley - Valperga'), findsOneWidget);
      expect(find.text('Jane Austen - Emma'), findsOneWidget);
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

    for (final (title, name) in [
      ('Mary Shelley - Valperga', 'valperga'),
      ('Jane Austen - Emma', 'emma'),
    ]) {
      final cover = tester.widget<PosterThumbnail>(
        find.descendant(
          of: find.widgetWithText(StateCard, title),
          matching: find.byType(PosterThumbnail),
        ),
      );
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

  testWidgets('puts a stuck download under Needs attention', (tester) async {
    final home = await _open(tester, seed: _seed);

    final stuck = find.widgetWithText(ListTile, 'Blocked.Book.EPUB');
    expect(stuck, findsOneWidget);
    expect(
      find.descendant(of: stuck, matching: find.text('Needs attention')),
      findsOneWidget,
    );
    await tester.ensureVisible(stuck);
    await tester.tap(stuck);
    await tester.pumpAndSettle();
    expect(location(tester), '/instances/${home.ids['Books']}/queue/2');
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
    final shortcut = find.widgetWithText(ListTile, 'Statistics');
    await tester.scrollUntilVisible(shortcut, 200, scrollable: _scrollable());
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

    expect(find.text('Nothing coming up in the next 30 days.'), findsOneWidget);
    expect(find.text('Nothing new in the last 7 days.'), findsOneWidget);
    expect(find.text('Nothing is in the queue.'), findsOneWidget);
    expect(find.text('No release has come out this week yet.'), findsOneWidget);
    await home.stop(tester);
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('is accessible at 320dp and 200% text, $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        size: const Size(320, 568),
        textScale: 2,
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
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      semantics.dispose();
      await home.stop(tester);
    });
  }
}

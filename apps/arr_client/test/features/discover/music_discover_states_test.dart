library;

import 'dart:async';

import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/features/discover/music_discover_page.dart';
import 'package:arr_client/features/discover/music_discover_parts.dart';
import 'package:arr_client/features/discover/music_genre_page.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../home/support.dart';
import 'music_support.dart';

void _seed(MusicOpened opened) {
  final id = opened.id;
  opened.library.items = [
    singer(id, 1, 'Air', genres: ['Electronic']),
    singer(id, 2, 'Boards of Canada', genres: ['Electronic']),
  ];
  opened.library.albums = [
    record(
      id,
      12,
      'Tomorrow Harvest',
      artistId: 2,
      artist: 'Boards of Canada',
      released: DateTime.utc(2013, 6, 5),
    ),
  ];
}

Finder get _chips => find.byType(MusicGenreChip);

Finder _chip(String name) =>
    find.descendant(of: _chips, matching: find.text(name));

GoRouter _router(WidgetTester tester) =>
    tester.widget<MaterialApp>(find.byType(MaterialApp)).routerConfig!
        as GoRouter;

List<MediaImage> _cover(String name) => [
  MediaImage(
    type: MediaImageType.cover,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

void _crowd(MusicOpened opened, {bool images = false}) {
  opened.library.items = [
    for (var i = 1; i <= 60; i++)
      singer(
        opened.id,
        i,
        'Artist ${i.toString().padLeft(2, '0')}',
        genres: ['Rock'],
        images: images ? _cover('artist$i') : const [],
      ),
  ];
}

void main() {
  testWidgets('an outcome that is not known reloads the row', (tester) async {
    final opened = await openMusicDiscover(tester, seed: _seed);
    opened.library.monitorFailure = const OutcomeUnknown();
    final before = opened.library.albumReads;

    await tester.tap(find.widgetWithText(FilledButton, 'Monitor').first);
    await tester.pumpAndSettle();

    expect(opened.library.albumReads, greaterThan(before));
    expect(opened.library.monitoredIds, isEmpty);
    await tester.pump(const Duration(seconds: 11));
    await finishMusic(tester, opened);
  });

  testWidgets('a failure that is known does not read the row again', (
    tester,
  ) async {
    final opened = await openMusicDiscover(tester, seed: _seed);
    opened.library.monitorFailure = const Unreachable();
    final before = opened.library.albumReads;

    await tester.tap(find.widgetWithText(FilledButton, 'Monitor').first);
    await tester.pumpAndSettle();

    expect(opened.library.albumReads, before);
    await tester.pump(const Duration(seconds: 11));
    await finishMusic(tester, opened);
  });

  testWidgets('with a saved list of artists Monitor is off, says why and the '
      'row has a Read at stamp', (tester) async {
    final opened = await openMusicDiscover(
      tester,
      seed: (opened) {
        _seed(opened);
        opened.library.failure = const Unreachable();
        opened.library.cached = Cached(
          List<LibraryItem>.of(opened.library.items),
          fetchedAt: DateTime(2026, 11, 20, 9, 30),
        );
      },
    );

    final button = find.widgetWithText(FilledButton, 'Monitor').first;
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expect(find.textContaining('Monitor is off'), findsOneWidget);
    expect(find.byType(ReadStamp), findsNWidgets(2));
    await tester.tap(button, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(opened.library.monitoredIds, isEmpty);
    await finishMusic(tester, opened);
  });

  testWidgets('Monitor is on when the artists were read now', (tester) async {
    final opened = await openMusicDiscover(tester, seed: _seed);

    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Monitor').first,
          )
          .onPressed,
      isNotNull,
    );
    expect(find.textContaining('Monitor is off'), findsNothing);
    await finishMusic(tester, opened);
  });

  testWidgets('the genre grid builds only the artists near the screen', (
    tester,
  ) async {
    final opened = await openMusicDiscover(
      tester,
      size: const Size(400, 900),
      seed: _crowd,
    );

    await tester.tap(_chip('Rock'));
    await tester.pumpAndSettle();

    final built = tester
        .widgetList(
          find.descendant(
            of: find.byType(MusicGenrePage),
            matching: find.byType(PosterCard, skipOffstage: false),
          ),
        )
        .length;
    expect(built, greaterThan(0));
    expect(built, lessThan(30));
    expect(find.text('Artist 60', skipOffstage: false), findsNothing);
    await finishMusic(tester, opened);
  });

  testWidgets('Coming soon and New for you build only the covers near the '
      'screen on this page', (tester) async {
    final opened = await openMusicDiscover(
      tester,
      size: const Size(400, 900),
      seed: (opened) {
        _seed(opened);
        for (var id = 1; id <= 40; id++) {
          opened.home
            ..imported(
              'Music',
              'Artist - Album $id',
              DateTime(2026, 11, 24, 18).subtract(Duration(hours: id)),
              id: 200 + id,
            )
            ..premiere(
              'Music',
              'Band - Next $id',
              DateTime(2026, 11, 27),
              id: 300 + id,
              kind: CalendarDateKind.releaseDate,
              state: ItemState.unreleased,
            );
        }
      },
    );

    final built = tester
        .widgetList(
          find.descendant(
            of: find.byType(MusicDiscoverPage),
            matching: find.byType(PosterCard, skipOffstage: false),
          ),
        )
        .length;
    expect(built, greaterThan(0));
    expect(built, lessThan(24));
    expect(find.text('Artist - Album 30', skipOffstage: false), findsNothing);
    expect(find.text('Band - Next 30', skipOffstage: false), findsNothing);
    await finishMusic(tester, opened);
  });

  testWidgets('with artwork off the genre grid asks for no image and builds '
      'none', (tester) async {
    final spy = ArtworkSpy();
    final opened = await openMusicDiscover(
      tester,
      spy: spy,
      artwork: false,
      seed: (opened) => _crowd(opened, images: true),
    );

    await tester.tap(_chip('Rock'));
    await tester.pumpAndSettle();

    expect(find.byType(PosterCard), findsWidgets);
    expect(spy.served, isEmpty);
    expect(find.byType(Image, skipOffstage: false), findsNothing);
    expect(
      find.descendant(
        of: find.byType(PosterCard).first,
        matching: find.byType(ArtworkPlaceholder),
      ),
      findsOneWidget,
    );
    await finishMusic(tester, opened);
  });

  testWidgets('with artwork on the genre grid asks the loader for covers', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final opened = await openMusicDiscover(
      tester,
      spy: spy,
      seed: (opened) => opened.library.items = [
        singer(opened.id, 1, 'Air', genres: ['Rock'], images: _cover('air')),
      ],
    );

    await tester.tap(_chip('Rock'));
    await tester.pumpAndSettle();

    expect(spy.served, contains(Uri.parse('https://images.invalid/air.jpg')));
    await tester.pump(const Duration(seconds: 11));
    await finishMusic(tester, opened);
  });

  testWidgets('a genre with a slash, an ampersand, a plus, a percent or '
      'accents opens its artists', (tester) async {
    const genres = ['AC/DC & Co', 'Café Ünï 日本', 'R&B+Soul', '100% Pop'];
    final opened = await openMusicDiscover(
      tester,
      seed: (opened) => opened.library.items = [
        for (final (i, genre) in genres.indexed)
          singer(opened.id, i + 1, 'Artist $i', genres: [genre]),
      ],
    );

    for (final (i, genre) in genres.indexed) {
      await tester.tap(_chip(genre));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(AppBar).last,
          matching: find.text(genre),
        ),
        findsOneWidget,
        reason: genre,
      );
      expect(find.text('Artist $i'), findsWidgets, reason: genre);
      expect(find.text('1 artist in your library'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    await finishMusic(tester, opened);
  });

  testWidgets('a genre card says the artist\'s own state in icon and word', (
    tester,
  ) async {
    final opened = await openMusicDiscover(
      tester,
      seed: (opened) => opened.library.items = [
        singer(opened.id, 1, 'Whole', genres: ['Rock']),
        singer(
          opened.id,
          2,
          'Absent',
          genres: ['Rock'],
          state: ItemState.missing,
        ),
        singer(
          opened.id,
          3,
          'Half',
          genres: ['Rock'],
          state: ItemState.partial,
        ),
      ],
    );

    await tester.tap(_chip('Rock'));
    await tester.pumpAndSettle();

    Finder card(String name) => find
        .ancestor(of: find.text(name), matching: find.byType(PosterCard))
        .first;
    expect(
      find.descendant(of: card('Absent'), matching: find.text('Missing')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: card('Absent'),
        matching: find.byIcon(Icons.error_outline),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: card('Half'),
        matching: find.text('Partly downloaded'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card('Whole'), matching: find.text('Downloaded')),
      findsOneWidget,
    );
    await finishMusic(tester, opened);
  });

  testWidgets('a genre nobody has says so', (tester) async {
    final opened = await openMusicDiscover(tester, seed: _seed);

    unawaited(
      _router(tester)
          .push<void>(serviceDiscoverGenreLocation(opened.id, 'Polka')),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('No artist in your library has this genre.'),
      findsOneWidget,
    );
    await finishMusic(tester, opened);
  });

  testWidgets('a genre route with no name says so and does not fail', (
    tester,
  ) async {
    final opened = await openMusicDiscover(tester, seed: _seed);

    unawaited(
      _router(tester).push<void>(
        '${serviceDiscoverLocation(opened.id)}/$serviceDiscoverGenrePath',
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('No artist in your library has this genre.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await finishMusic(tester, opened);
  });
}

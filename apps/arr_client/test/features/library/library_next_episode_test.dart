library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/features/library/library_details.dart';
import 'package:arr_client/features/library/library_entry.dart';
import 'package:arr_client/features/library/library_overview_tile.dart';
import 'package:arr_client/features/library/library_tiles.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

class _NoArtwork implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
}

final _now = DateTime(2026, 12, 18, 12);

Movie _movie(
  String title, {
  int id = 1,
  ItemState state = ItemState.unreleased,
  DateTime? inCinemas,
  DateTime? digital,
  DateTime? physical,
}) => Movie(
  ref: ItemRef(instanceId: 'x', kind: MediaKind.movie, remoteId: id),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: true,
  state: state,
  year: 2027,
  inCinemas: inCinemas,
  digitalRelease: digital,
  physicalRelease: physical,
);

Series _series(
  String title, {
  int id = 1,
  SeriesStatus status = SeriesStatus.continuing,
  DateTime? next,
}) => Series(
  ref: ItemRef(instanceId: 'x', kind: MediaKind.series, remoteId: id),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: true,
  state: ItemState.partial,
  status: status,
  nextAiring: next,
  episodeFileCount: 3,
  episodeCount: 8,
  totalEpisodeCount: 8,
);

const _display = LibraryDisplay(
  shown: {LibraryDetail.title, LibraryDetail.next},
);

Widget _host({
  required Widget body,
  bool trueBlack = false,
  bool relative = true,
}) => DisplayFormatsScope(
  preferences: DisplayPreferences(relativeDates: relative),
  child: MaterialApp(
    theme: ArrTheme.light(),
    darkTheme: ArrTheme.dark(trueBlack: trueBlack),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: body),
  ),
);

Widget _tiles(List<LibraryItem> items) => ListView(
  children: [
    for (final item in items) ...[
      LibraryOverviewTile(
        entry: LibraryEntry(item),
        artwork: _NoArtwork(),
        display: _display,
        names: const LibraryNames(),
        now: _now,
        onTap: () {},
      ),
      Builder(
        builder: (context) => SizedBox(
          height: LibraryListTile.height(
            context,
            kind: item.ref.kind,
            display: _display,
          ),
          child: LibraryListTile(
            entry: LibraryEntry(item),
            artwork: _NoArtwork(),
            fact: null,
            display: _display,
            now: _now,
            onTap: () {},
          ),
        ),
      ),
      Builder(
        builder: (context) {
          const tile = 144.0;
          return SizedBox(
            width: tile,
            height: LibraryGridTile.height(
              context,
              tile,
              showsInstance: false,
              kind: item.ref.kind,
              display: _display,
            ),
            child: LibraryGridTile(
              entry: LibraryEntry(item),
              artwork: _NoArtwork(),
              width: tile,
              fact: null,
              display: _display,
              now: _now,
              onTap: () {},
            ),
          );
        },
      ),
    ],
  ],
);

void main() {
  group('the next release of a movie', () {
    test('is the earliest of the three that is not past', () {
      final release = nextRelease(
        _movie(
          'A',
          inCinemas: DateTime.utc(2026, 12, 1),
          digital: DateTime.utc(2027, 2, 10),
          physical: DateTime.utc(2027, 1, 12),
        ),
        _now,
      );

      expect(release?.kind, ReleaseKind.physical);
      expect(release?.date, DateTime(2027, 1, 12));
    });

    test('names each kind', () {
      expect(
        nextRelease(
          _movie('A', inCinemas: DateTime.utc(2027, 3, 3)),
          _now,
        )?.kind,
        ReleaseKind.inCinemas,
      );
      expect(
        nextRelease(
          _movie('A', digital: DateTime.utc(2027, 1, 12)),
          _now,
        )?.kind,
        ReleaseKind.digital,
      );
    });

    test('is none when no date is known', () {
      expect(nextRelease(_movie('A'), _now), isNull);
      expect(movieReleaseDays(_movie('A')), isEmpty);
    });

    test('is none when every known date is past', () {
      final movie = _movie(
        'A',
        inCinemas: DateTime.utc(2026, 1, 1),
        digital: DateTime.utc(2026, 12, 17),
        physical: DateTime.utc(2026, 6, 6),
      );

      expect(nextRelease(movie, _now), isNull);
      expect(movieReleaseDays(movie), hasLength(3));
    });

    for (final (zone, clocks) in [
      (
        'west of UTC, where the phone reads the 17th at UTC midnight',
        [
          DateTime(2026, 12, 18),
          DateTime(2026, 12, 18, 12),
          DateTime(2026, 12, 18, 23, 59),
        ],
      ),
      (
        'east of UTC, where the phone reads the 18th after UTC midnight',
        [DateTime(2026, 12, 18, 0, 1), DateTime(2026, 12, 18, 14)],
      ),
    ]) {
      for (final now in clocks) {
        test('keeps a release of today at UTC midnight, $zone, at $now', () {
          final release = nextRelease(
            _movie('A', digital: DateTime.utc(2026, 12, 18)),
            now,
          );

          expect(release?.kind, ReleaseKind.digital);
          expect(release?.date, DateTime(2026, 12, 18));
        });

        test(
          'drops a release of yesterday at UTC midnight, $zone, at $now',
          () {
            expect(
              nextRelease(
                _movie('A', digital: DateTime.utc(2026, 12, 17)),
                now,
              ),
              isNull,
            );
          },
        );

        test('keeps a release of tomorrow at UTC midnight, $zone, at $now', () {
          expect(
            nextRelease(
              _movie('A', digital: DateTime.utc(2026, 12, 19)),
              now,
            )?.date,
            DateTime(2026, 12, 19),
          );
        });
      }
    }

    test('reads the stored day whatever the time of day in the value', () {
      expect(
        nextRelease(
          _movie('A', digital: DateTime.utc(2026, 12, 18, 23, 30)),
          DateTime(2026, 12, 18, 9),
        )?.date,
        DateTime(2026, 12, 18),
      );
    });
  });

  group('the next episode of a series', () {
    test('is the airing that is not past', () {
      expect(
        nextEpisode(_series('A', next: DateTime(2026, 12, 20)), _now),
        DateTime(2026, 12, 20),
      );
      expect(
        nextEpisode(_series('A', next: DateTime(2026, 12, 18)), _now),
        DateTime(2026, 12, 18),
      );
    });

    test('is none when it is unknown or past', () {
      expect(nextEpisode(_series('A'), _now), isNull);
      expect(
        nextEpisode(_series('A', next: DateTime(2026, 12, 17)), _now),
        isNull,
      );
    });
  });

  group('the tiles', () {
    final items = <LibraryItem>[
      _movie('Digital Soon', id: 1, digital: DateTime.utc(2026, 12, 28)),
      _movie('Cinema Soon', id: 2, inCinemas: DateTime.utc(2026, 12, 29)),
      _movie('Nowhere', id: 3),
      _movie(
        'Out Already',
        id: 4,
        state: ItemState.missing,
        digital: DateTime.utc(2027, 1, 1),
      ),
      _series('Airing', id: 5, next: DateTime(2026, 12, 30)),
      _series('Waiting', id: 6),
      _series('Over', id: 7, status: SeriesStatus.ended),
    ];

    testWidgets('say what is next in the three layouts, in grey with an icon', (
      tester,
    ) async {
      useScreenSize(tester, 400, 4000);
      await tester.pumpWidget(_host(body: _tiles(items)));
      await tester.pumpAndSettle();

      expect(find.textContaining('Digital Mon 28 Dec'), findsNWidgets(3));
      expect(find.textContaining('In cinemas Tue 29 Dec'), findsNWidgets(3));
      expect(find.text('Date not announced'), findsNWidgets(2));
      expect(find.textContaining('Next: Wed 30 Dec'), findsNWidgets(3));
      expect(find.textContaining('No next episode known'), findsNWidgets(3));
      expect(find.byIcon(Icons.cloud_outlined), findsWidgets);
      expect(find.byIcon(Icons.theaters_outlined), findsWidgets);
      expect(find.byIcon(Icons.event_busy_outlined), findsWidgets);
      expect(find.byType(Image), findsNothing);
      expect(find.text('Unreleased'), findsWidgets);
    });

    testWidgets('say nothing extra for an ended series or a movie that is '
        'out', (tester) async {
      useScreenSize(tester, 400, 4000);
      await tester.pumpWidget(
        _host(
          body: _tiles([
            _series('Over', status: SeriesStatus.ended),
            _series('Soon', id: 2, status: SeriesStatus.upcoming),
            _series(
              'Gone',
              id: 3,
              status: SeriesStatus.deleted,
              next: DateTime(2026, 12, 30),
            ),
            _series(
              'Odd',
              id: 4,
              status: SeriesStatus.unknown,
              next: DateTime(2026, 12, 30),
            ),
            _movie(
              'Out',
              state: ItemState.missing,
              digital: DateTime.utc(2027),
            ),
          ]),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Next'), findsNothing);
      expect(find.textContaining('episode'), findsNothing);
      expect(find.textContaining('Digital'), findsNothing);
      expect(find.text('Date not announced'), findsNothing);
    });

    testWidgets('say the next episode of an upcoming series', (tester) async {
      useScreenSize(tester, 400, 4000);
      await tester.pumpWidget(
        _host(
          body: _tiles([
            _series(
              'Soon',
              status: SeriesStatus.upcoming,
              next: DateTime(2026, 12, 30),
            ),
          ]),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Next: Wed 30 Dec'), findsNWidgets(3));
    });

    testWidgets('say nothing for an unreleased movie whose dates are all '
        'past', (tester) async {
      useScreenSize(tester, 400, 4000);
      await tester.pumpWidget(
        _host(
          body: _tiles([
            _movie('Stale', inCinemas: DateTime.utc(2026, 11, 18)),
          ]),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Date not announced'), findsNothing);
      expect(find.textContaining('In cinemas'), findsNothing);
    });

    testWidgets('show the day of a date-only release, not the day before', (
      tester,
    ) async {
      useScreenSize(tester, 400, 4000);
      await tester.pumpWidget(
        _host(
          body: _tiles([_movie('Today', digital: DateTime.utc(2026, 12, 18))]),
          relative: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Digital Fri 18 Dec'), findsNWidgets(3));
      expect(find.textContaining('17 Dec'), findsNothing);
    });

    testWidgets('follow the relative dates preference', (tester) async {
      useScreenSize(tester, 400, 4000);
      final tomorrow = _series('Airing', next: DateTime(2026, 12, 19));
      await tester.pumpWidget(_host(body: _tiles([tomorrow])));
      await tester.pumpAndSettle();
      expect(find.textContaining('Next: Tomorrow'), findsNWidgets(3));

      await tester.pumpWidget(_host(body: _tiles([tomorrow]), relative: false));
      await tester.pumpAndSettle();
      expect(find.textContaining('Next: Sat 19 Dec'), findsNWidgets(3));
      expect(find.textContaining('Tomorrow'), findsNothing);
    });

    testWidgets('are left out when the option is off', (tester) async {
      useScreenSize(tester, 400, 4000);
      await tester.pumpWidget(
        _host(
          body: Builder(
            builder: (context) => LibraryListTile(
              entry: LibraryEntry(_movie('Nowhere')),
              artwork: _NoArtwork(),
              fact: null,
              display: const LibraryDisplay(),
              now: _now,
              onTap: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Date not announced'), findsNothing);
    });

    testWidgets('read the whole date to TalkBack', (tester) async {
      final semantics = tester.ensureSemantics();
      useScreenSize(tester, 400, 4000);
      await tester.pumpWidget(
        _host(
          body: _tiles([
            _movie('Digital Soon', digital: DateTime.utc(2026, 12, 28)),
          ]),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel(
          RegExp('Digital Soon.*Unreleased.*Digital Monday, December 28, 2026'),
        ),
        findsWidgets,
      );
      semantics.dispose();
    });

    for (final (mode, trueBlack) in [
      ('light and dark', false),
      ('light and true black', true),
    ]) {
      for (final scale in [for (var step = 4; step <= 12; step++) step / 4]) {
        testWidgets('are accessible at 320 dp, $scale x text, $mode', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          useScreenSize(tester, 320, 1600);
          useTextScale(tester, scale);
          await tester.pumpWidget(
            _host(body: _tiles(items), trueBlack: trueBlack),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(Image), findsNothing);
          await expectAccessibleThroughout(tester, pages: 200);
          semantics.dispose();
        });
      }
    }

    testWidgets('keep a long grid lazy', (tester) async {
      useScreenSize(tester, 400, 800);
      await tester.pumpWidget(
        _host(
          body: Builder(
            builder: (context) {
              const tile = 144.0;
              final height = LibraryGridTile.height(
                context,
                tile,
                showsInstance: false,
                kind: MediaKind.movie,
                display: _display,
              );
              return GridView.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisExtent: height,
                ),
                itemCount: 400,
                itemBuilder: (context, index) => LibraryGridTile(
                  entry: LibraryEntry(_movie('Film $index', id: index)),
                  artwork: _NoArtwork(),
                  width: tile,
                  fact: null,
                  display: _display,
                  now: _now,
                  onTap: () {},
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final built = find.byType(LibraryGridTile, skipOffstage: false);
      expect(built, findsWidgets);
      expect(built.evaluate().length, lessThan(40));
      expect(find.text('Date not announced'), findsWidgets);
    });
  });
}

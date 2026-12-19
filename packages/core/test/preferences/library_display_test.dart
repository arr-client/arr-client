import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LibraryDisplay', () {
    test('offers each layout the options Sonarr offers its view', () {
      expect(
        LibraryDisplay.offered(LibraryLayout.grid),
        containsAll([
          LibraryDetail.title,
          LibraryDetail.monitored,
          LibraryDetail.qualityProfile,
          LibraryDetail.tags,
          LibraryDetail.searchAction,
          LibraryDetail.progress,
        ]),
      );
      expect(
        LibraryDisplay.offered(LibraryLayout.overview),
        containsAll([
          LibraryDetail.network,
          LibraryDetail.previousAiring,
          LibraryDetail.added,
          LibraryDetail.seasons,
          LibraryDetail.path,
          LibraryDetail.size,
        ]),
      );
      expect(
        LibraryDisplay.offered(LibraryLayout.list),
        isNot(contains(LibraryDetail.title)),
      );
      expect(LibraryDisplay.offersPosterSize(LibraryLayout.list), isFalse);
      expect(LibraryDisplay.offersPosterSize(LibraryLayout.grid), isTrue);
      expect(LibraryDisplay.offersPosterSize(LibraryLayout.overview), isTrue);
    });

    test('shows the title and the progress of the grid and the overview', () {
      expect(LibraryDisplay.defaultsFor(LibraryLayout.grid).shown, {
        LibraryDetail.title,
        LibraryDetail.next,
        LibraryDetail.progress,
      });
      expect(
        LibraryDisplay.defaultsFor(LibraryLayout.overview)
            .shows(LibraryDetail.progress),
        isTrue,
      );
      expect(
        LibraryDisplay.defaultsFor(LibraryLayout.overview)
            .shows(LibraryDetail.searchAction),
        isFalse,
      );
    });

    test('turns one detail on and off without touching the others', () {
      final base = LibraryDisplay.defaultsFor(LibraryLayout.overview);

      final on = base.withDetail(LibraryDetail.path, on: true);
      final off = on.withDetail(LibraryDetail.network, on: false);

      expect(on.shows(LibraryDetail.path), isTrue);
      expect(on.shows(LibraryDetail.network), isTrue);
      expect(off.shows(LibraryDetail.network), isFalse);
      expect(off.shows(LibraryDetail.path), isTrue);
      expect(off.posterSize, base.posterSize);
    });

    test('keeps what is next off in a layout saved before it existed', () {
      final saved = LibraryDisplays.fromJson({
        'grid': {
          'posterSize': 'medium',
          'shown': ['title', 'progress'],
        },
      });

      expect(saved.of(LibraryLayout.grid).shows(LibraryDetail.next), isFalse);
      expect(saved.of(LibraryLayout.list).shows(LibraryDetail.next), isTrue);
    });

    test('round trips through JSON', () {
      const display = LibraryDisplay(
        posterSize: PosterSize.small,
        shown: {LibraryDetail.tags, LibraryDetail.searchAction},
      );

      expect(LibraryDisplay.fromJson(display.toJson()), display);
    });

    test('ignores what it does not know and reads damage as nothing', () {
      expect(
        LibraryDisplay.fromJson({
          'posterSize': 'huge',
          'shown': ['title', 'sparkles', 4],
        }),
        const LibraryDisplay(shown: {LibraryDetail.title}),
      );
      expect(LibraryDisplay.fromJson('x'), isNull);
      expect(LibraryDisplay.fromJson({'posterSize': 'large'}), isNull);
    });
  });

  group('LibraryDisplays', () {
    test('keep a layout apart from the others and drop it on reset', () {
      const large = LibraryDisplay(posterSize: PosterSize.large);
      final displays = const LibraryDisplays().replacing(
        LibraryLayout.overview,
        large,
      );

      expect(displays.of(LibraryLayout.overview), large);
      expect(
        displays.of(LibraryLayout.grid),
        LibraryDisplay.defaultsFor(LibraryLayout.grid),
      );
      expect(
        displays.without(LibraryLayout.overview).of(LibraryLayout.overview),
        LibraryDisplay.defaultsFor(LibraryLayout.overview),
      );
    });

    test('round trip through JSON and skip a layout this version lacks', () {
      const large = LibraryDisplay(posterSize: PosterSize.large);
      final displays = const LibraryDisplays().replacing(
        LibraryLayout.grid,
        large,
      );

      final json = {...displays.toJson(), 'carousel': large.toJson()};

      expect(LibraryDisplays.fromJson(json), displays);
    });
  });

  group('LibraryDisplay of a movie', () {
    const movie = MediaKind.movie;

    test('offers the facts of a movie in every layout and no episodes', () {
      for (final layout in LibraryLayout.values) {
        final offered = LibraryDisplay.offered(layout, kind: movie);
        expect(
          offered,
          containsAll([
            LibraryDetail.monitored,
            LibraryDetail.runtime,
            LibraryDetail.rating,
            LibraryDetail.certification,
            LibraryDetail.inCinemas,
            LibraryDetail.digitalRelease,
            LibraryDetail.physicalRelease,
            LibraryDetail.qualityProfile,
            LibraryDetail.size,
            LibraryDetail.tags,
            LibraryDetail.searchAction,
          ]),
          reason: layout.name,
        );
        expect(offered, isNot(contains(LibraryDetail.progress)));
        expect(offered, isNot(contains(LibraryDetail.network)));
        expect(offered, isNot(contains(LibraryDetail.seasons)));
        expect(offered, isNot(contains(LibraryDetail.previousAiring)));
      }
    });

    test(
      'offers the year in the grid only and the path in the overview only',
      () {
        expect(
          LibraryDisplay.offered(LibraryLayout.grid, kind: movie),
          contains(LibraryDetail.year),
        );
        expect(
          LibraryDisplay.offered(LibraryLayout.list, kind: movie),
          isNot(contains(LibraryDetail.year)),
        );
        expect(
          LibraryDisplay.offered(LibraryLayout.overview, kind: movie),
          contains(LibraryDetail.path),
        );
        expect(
          LibraryDisplay.offered(LibraryLayout.grid, kind: movie),
          isNot(contains(LibraryDetail.path)),
        );
        expect(
          LibraryDisplay.offered(LibraryLayout.list, kind: movie),
          isNot(contains(LibraryDetail.path)),
        );
      },
    );

    test('keeps the details of a series where they were', () {
      expect(
        LibraryDisplay.offered(LibraryLayout.grid),
        isNot(contains(LibraryDetail.runtime)),
      );
      expect(
        LibraryDisplay.offered(LibraryLayout.overview),
        isNot(contains(LibraryDetail.year)),
      );
      expect(LibraryDisplay.defaultsFor(LibraryLayout.grid).shown, {
        LibraryDetail.title,
        LibraryDetail.next,
        LibraryDetail.progress,
      });
      expect(LibraryDisplay.captionDetails(LibraryLayout.grid), [
        LibraryDetail.monitored,
        LibraryDetail.next,
        LibraryDetail.qualityProfile,
        LibraryDetail.tags,
      ]);
      expect(LibraryDisplay.captionDetails(LibraryLayout.list), [
        LibraryDetail.monitored,
        LibraryDetail.next,
        LibraryDetail.qualityProfile,
        LibraryDetail.tags,
      ]);
    });

    test('offers what is next to series and movies only', () {
      for (final layout in LibraryLayout.values) {
        expect(LibraryDisplay.offered(layout), contains(LibraryDetail.next));
        expect(
          LibraryDisplay.offered(layout, kind: movie),
          contains(LibraryDetail.next),
        );
        for (final kind in [
          MediaKind.artist,
          MediaKind.author,
          MediaKind.book,
        ]) {
          expect(
            LibraryDisplay.offered(layout, kind: kind),
            isNot(contains(LibraryDetail.next)),
          );
          expect(
            LibraryDisplay.defaultsFor(
              layout,
              kind: kind,
            ).shows(LibraryDetail.next),
            isFalse,
          );
        }
      }
    });

    test('puts the title, the search and the bar outside the caption', () {
      for (final layout in LibraryLayout.values) {
        final caption = LibraryDisplay.captionDetails(layout, kind: movie);
        expect(caption, isNot(contains(LibraryDetail.title)));
        expect(caption, isNot(contains(LibraryDetail.searchAction)));
        expect(caption, isNot(contains(LibraryDetail.progress)));
        expect(caption, contains(LibraryDetail.runtime));
      }
    });

    test('starts with the title in the grid and nothing in the list', () {
      expect(
        LibraryDisplay.defaultsFor(LibraryLayout.grid, kind: movie).shown,
        {LibraryDetail.title, LibraryDetail.next},
      );
      expect(
        LibraryDisplay.defaultsFor(LibraryLayout.list, kind: movie).shown,
        {LibraryDetail.next},
      );
      expect(
        LibraryDisplay.defaultsFor(LibraryLayout.overview, kind: movie).shown,
        {
          LibraryDetail.monitored,
          LibraryDetail.next,
          LibraryDetail.runtime,
          LibraryDetail.qualityProfile,
        },
      );
    });

    test('falls back to the defaults of a movie', () {
      expect(
        const LibraryDisplays().of(LibraryLayout.overview, kind: movie),
        LibraryDisplay.defaultsFor(LibraryLayout.overview, kind: movie),
      );
      expect(
        const LibraryDisplays().of(LibraryLayout.overview),
        LibraryDisplay.defaultsFor(LibraryLayout.overview),
      );
    });

    test('round trips the new details through JSON by name', () {
      const display = LibraryDisplay(
        posterSize: PosterSize.small,
        shown: {
          LibraryDetail.year,
          LibraryDetail.runtime,
          LibraryDetail.rating,
          LibraryDetail.certification,
          LibraryDetail.inCinemas,
          LibraryDetail.digitalRelease,
          LibraryDetail.physicalRelease,
        },
      );
      final json = display.toJson();
      expect(json['shown'], [
        'year',
        'runtime',
        'rating',
        'certification',
        'inCinemas',
        'digitalRelease',
        'physicalRelease',
      ]);
      expect(LibraryDisplay.fromJson(json), display);
    });

    test('skips a detail this version does not know', () {
      final display = LibraryDisplay.fromJson({
        'posterSize': 'large',
        'shown': ['runtime', 'hologram'],
      });
      expect(display?.shown, {LibraryDetail.runtime});
    });
  });
}

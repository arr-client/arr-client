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
}

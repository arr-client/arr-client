library;

import 'package:arr_client/features/discover/music_discover_data.dart';
import 'package:arr_client/features/discover/music_more_rail.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'music_support.dart';

void main() {
  group('release dates are dates, not instants', () {
    test('the day of a release is the day Lidarr wrote, in any zone', () {
      final written = DateTime.utc(2026, 12, 20);

      final day = releaseDay(written);

      expect(day, DateTime(2026, 12, 20));
      expect(day.hour, 0);
    });

    test('albums on one written day keep their order in any zone', () {
      final artists = [singer('m', 1, 'A')];
      final albums = [
        record(
          'm',
          1,
          'Later',
          artistId: 1,
          artist: 'A',
          released: DateTime.utc(2026, 12, 21),
        ),
        record(
          'm',
          2,
          'Earlier',
          artistId: 1,
          artist: 'A',
          released: DateTime.utc(2026, 12, 20),
        ),
      ];

      final more = moreFromFollowed(albums, artists);

      expect(more.shown.map((album) => album.title), ['Later', 'Earlier']);
    });
  });

  testWidgets('a card says the release day Lidarr wrote and not the day '
      'before or after in this zone', (tester) async {
    final opened = await openMusicDiscover(
      tester,
      seed: (opened) {
        opened.library.items = [singer(opened.id, 1, 'Air')];
        opened.library.albums = [
          record(
            opened.id,
            1,
            'Edge One',
            artistId: 1,
            artist: 'Air',
            released: DateTime.utc(2026, 12, 20),
          ),
          record(
            opened.id,
            2,
            'Edge Two',
            artistId: 1,
            artist: 'Air',
            released: DateTime.utc(2026, 1, 1),
          ),
        ];
      },
    );

    final locale = MaterialLocalizations.of(
      tester.element(find.text('More from artists you follow')),
    );
    final first = locale.formatShortDate(DateTime(2026, 12, 20));
    final second = locale.formatShortDate(DateTime(2026, 1, 1));
    expect(find.text(first), findsOneWidget);
    expect(find.text(second), findsOneWidget);
    await finishMusic(tester, opened);
  });
}

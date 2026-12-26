import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/models/library_record.dart';
import 'package:lidarr/src/screens/album_filter.dart';

import '../contract/support.dart';

final _now = DateTime(2026, 12, 17, 12);

Album _album({
  bool monitored = true,
  DateTime? released,
  int files = 0,
  int tracks = 10,
  ItemState state = ItemState.missing,
}) => Album(
  ref: albumRef(1),
  title: 'Title',
  sortTitle: 'title',
  monitored: monitored,
  state: state,
  releaseDate: released,
  trackFileCount: files,
  trackCount: tracks,
);

void main() {
  final past = DateTime.utc(2000);
  final future = DateTime.utc(2030);

  group('missing', () {
    test('is released, monitored and lacking tracks', () {
      expect(albumIsMissing(_album(released: past), now: _now), isTrue);
    });

    test('is not so while the album is not released yet', () {
      expect(albumIsMissing(_album(released: future), now: _now), isFalse);
    });

    test('is so on the day of release', () {
      expect(
        albumIsMissing(_album(released: DateTime.utc(2026, 12, 17)), now: _now),
        isTrue,
      );
    });

    test('follows the calendar day of the release, east of UTC', () {
      final morning = DateTime(2026, 12, 18, 8);
      expect(
        albumIsMissing(
          _album(released: DateTime.utc(2026, 12, 18, 12)),
          now: morning,
        ),
        isTrue,
      );
    });

    test('follows the calendar day of the release, west of UTC', () {
      final evening = DateTime(2026, 12, 17, 23);
      expect(
        albumIsMissing(
          _album(released: DateTime.utc(2026, 12, 18)),
          now: evening,
        ),
        isFalse,
      );
    });

    test('turns at midnight of the local day', () {
      final release = DateTime.utc(2026, 12, 18);
      final last = DateTime(2026, 12, 17, 23, 59, 59);
      final first = DateTime(2026, 12, 18);
      expect(albumIsMissing(_album(released: release), now: last), isFalse);
      expect(albumIsMissing(_album(released: release), now: first), isTrue);
    });

    test('agrees with the state of the row for the same album', () {
      for (final (now, release) in [
        (DateTime(2026, 12, 18, 8), DateTime.utc(2026, 12, 18, 12)),
        (DateTime(2026, 12, 17, 23), DateTime.utc(2026, 12, 18)),
        (DateTime(2026, 12, 18), DateTime.utc(2026, 12, 18)),
      ]) {
        final row = albumState(
          {
            'monitored': true,
            'releaseDate': release.toIso8601String(),
            'statistics': {'trackFileCount': 0, 'trackCount': 10},
          },
          queue: QueueEffect.none,
          now: now,
        );
        expect(
          albumIsMissing(_album(released: release), now: now),
          row == ItemState.missing,
          reason: '$now $release',
        );
      }
    });

    test('is not so when the album is not monitored', () {
      expect(
        albumIsMissing(_album(monitored: false, released: past), now: _now),
        isFalse,
      );
    });

    test('is not so when every track is on disk', () {
      expect(
        albumIsMissing(_album(released: past, files: 10), now: _now),
        isFalse,
      );
    });

    test('is so when only some tracks are on disk', () {
      expect(
        albumIsMissing(_album(released: past, files: 9), now: _now),
        isTrue,
      );
    });

    test('is not so when no track is wanted', () {
      expect(
        albumIsMissing(_album(released: past, tracks: 0), now: _now),
        isFalse,
      );
    });

    test('is so for an album being downloaded that has no files yet', () {
      expect(
        albumIsMissing(
          _album(released: past, state: ItemState.downloading),
          now: _now,
        ),
        isTrue,
      );
    });

    test('is so with no release date', () {
      expect(albumIsMissing(_album(), now: _now), isTrue);
    });
  });

  group('the filters', () {
    final albums = [
      _album(released: past),
      _album(released: past, files: 10),
      _album(released: future),
      _album(monitored: false, released: past),
    ];

    test('all keeps every album', () {
      expect(
        albums.where(
          (album) => albumMatches(AlbumFilter.all, album, now: _now),
        ),
        hasLength(4),
      );
    });

    test('count each kind', () {
      expect(albumFilterCounts(albums, now: _now), {
        AlbumFilter.all: 4,
        AlbumFilter.missing: 1,
        AlbumFilter.monitored: 3,
        AlbumFilter.unmonitored: 1,
      });
    });

    test('count nothing for no albums', () {
      expect(albumFilterCounts(const [], now: _now).values.toSet(), {0});
    });
  });

  group('the state a calendar album carries', () {
    ItemState stateOf({required bool monitored, required int files}) =>
        albumState(
          {
            'monitored': monitored,
            'releaseDate': DateTime.utc(2026, 12, 15).toIso8601String(),
            'statistics': {'trackFileCount': files, 'trackCount': 10},
          },
          queue: QueueEffect.none,
          now: _now,
        );

    test('an unmonitored album with every track on disk is downloaded', () {
      expect(stateOf(monitored: false, files: 10), ItemState.downloaded);
    });

    test('an unmonitored album without every track stays unmonitored or '
        'partial', () {
      expect(stateOf(monitored: false, files: 0), ItemState.unmonitored);
      expect(stateOf(monitored: false, files: 4), ItemState.partial);
    });
  });
}

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/screens/album_filter.dart';

import '../contract/support.dart';

final _now = DateTime.utc(2026, 12, 17);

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
      expect(albumIsMissing(_album(released: _now), now: _now), isTrue);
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
}

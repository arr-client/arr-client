import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Harness _library() {
  final harness = Harness();
  harness.server.albums
    ..clear()
    ..addAll([
      for (final record in records('album_library'))
        {...record, 'monitored': false},
    ]);
  return harness;
}

void main() {
  group('the albums Discover music builds Released lately from', () {
    test('every recorded album has a release day at midnight UTC and an '
        'artist', () async {
      final harness = _library();

      final albums = await ok(
        (harness.library as UnmonitoredAlbums).unmonitoredAlbums(),
      );

      expect(albums, isNotEmpty);
      for (final album in albums) {
        final release = album.releaseDate;
        expect(release, isNotNull);
        expect(release!.isUtc, isTrue);
        expect(
          [release.hour, release.minute, release.second],
          [0, 0, 0],
          reason: album.title,
        );
        expect(album.parent?.kind, MediaKind.artist);
        expect(album.monitored, isFalse);
      }
    });

    test('the recorded albums are albums, EPs and singles', () async {
      final harness = _library();

      final albums = await ok(
        (harness.library as UnmonitoredAlbums).unmonitoredAlbums(),
      );

      expect({for (final album in albums) album.albumType}, {
        'Album',
        'EP',
        'Single',
      });
    });
  });
}

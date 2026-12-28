import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _versions = ['3.1.6.5079', '2.0.7.3849'];

Harness _library(String version) {
  final recorded =
      (jsonDecode(
                File('test/fixtures/$version/album_library.json')
                    .readAsStringSync(),
              )!
              as List<Object?>)
          .cast<Map<String, Object?>>();
  final harness = Harness();
  harness.server.albums
    ..clear()
    ..addAll([
      for (final record in recorded) {...record, 'monitored': false},
    ]);
  return harness;
}

void main() {
  for (final version in _versions) {
    group(
      'the albums Discover music builds Released lately from, $version',
      () {
        test('every recorded album has a release day at midnight UTC and an '
            'artist', () async {
          final harness = _library(version);

          final albums = await ok(
            (harness.library as UnmonitoredAlbums).unmonitoredAlbums(),
          );

          expect(albums, hasLength(30));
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
          final harness = _library(version);

          final albums = await ok(
            (harness.library as UnmonitoredAlbums).unmonitoredAlbums(),
          );

          expect(
            {for (final album in albums) album.albumType},
            {'Album', 'EP', 'Single'},
          );
        });
      },
    );
  }
}

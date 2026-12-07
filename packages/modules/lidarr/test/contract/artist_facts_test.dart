import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Map<String, Object?> _object(Object? value) => value! as Map<String, Object?>;

Future<Artist> _artist(Harness harness, [int id = 1]) async =>
    (await ok(harness.library.item(artistRef(id)))) as Artist;

void main() {
  group('the facts of an artist', () {
    test('are read from the recorded answer', () async {
      final harness = Harness();
      final raw = byId(harness.server.artists, 1);

      final artist = await _artist(harness);

      expect(artist.artistType, raw['artistType']);
      expect(artist.status, SeriesStatus.continuing);
      expect(artist.genres, raw['genres']);
      expect(artist.lastAlbumTitle, _object(raw['lastAlbum'])['title']);
      expect(
        artist.lastAlbum,
        DateTime.parse(_object(raw['lastAlbum'])['releaseDate']! as String),
      );
      expect(artist.nextAlbum, isNull);
      expect(artist.nextAlbumTitle, isNull);
      expect(artist.ratings, hasLength(1));
      expect(artist.ratings.single.value, _object(raw['ratings'])['value']);
      expect(artist.ratings.single.votes, _object(raw['ratings'])['votes']);
      final link = _object((raw['links']! as List<Object?>).single);
      expect(artist.links, hasLength(1));
      expect(artist.links.single.name, link['name']);
      expect('${artist.links.single.url}', link['url']);
    });

    test('an artist the server records with every link and a new-item '
        'choice of new keeps them all', () async {
      final harness = Harness();
      harness.server.artists
        ..clear()
        ..addAll(records('artist_monitor_new'));
      final raw = harness.server.artists.single;

      final artist = await _artist(harness);

      expect(artist.links, hasLength((raw['links']! as List<Object?>).length));
      expect(artist.albumCount, _object(raw['statistics'])['albumCount']);
      expect(artist.lastAlbumTitle, isNotNull);
    });

    test(
      'the new-item choice of new is read, and unknown ones are not',
      () async {
        final harness = Harness();
        harness.server.artists
          ..clear()
          ..addAll(records('artist_monitor_new'));
        final raw = harness.server.artists.single;
        expect(raw['monitorNewItems'], 'new');

        final artist = await _artist(harness);
        expect(artist.monitorNewItems, MonitorNewItems.newOnes);

        raw['monitorNewItems'] = 'something';
        expect(
          (await _artist(harness)).monitorNewItems,
          MonitorNewItems.unknown,
        );
        for (final (wire, choice) in [
          ('all', MonitorNewItems.all),
          ('none', MonitorNewItems.none),
        ]) {
          raw['monitorNewItems'] = wire;
          expect((await _artist(harness)).monitorNewItems, choice);
        }
      },
    );

    test('leave out what the server omits', () async {
      final harness = Harness();
      final raw = byId(harness.server.artists, 1)
        ..remove('artistType')
        ..remove('genres')
        ..remove('ratings')
        ..remove('links')
        ..remove('lastAlbum')
        ..remove('status');

      final artist = await _artist(harness);

      expect(raw.containsKey('links'), isFalse);
      expect(artist.artistType, isNull);
      expect(artist.genres, isEmpty);
      expect(artist.ratings, isEmpty);
      expect(artist.links, isEmpty);
      expect(artist.lastAlbum, isNull);
      expect(artist.lastAlbumTitle, isNull);
      expect(artist.status, SeriesStatus.unknown);
    });

    test('keep a link only when it has a name and a web address', () async {
      final harness = Harness();
      byId(harness.server.artists, 1)['links'] = [
        {'name': 'script', 'url': 'javascript:alert(1)'},
        {'name': 'good', 'url': 'https://example.invalid/artist'},
        {'name': 'plain', 'url': 'http://example.invalid/artist'},
        {'name': 'relative', 'url': '/artist'},
        {'name': 'ftp', 'url': 'ftp://example.invalid/artist'},
        {'name': '', 'url': 'https://example.invalid/unnamed'},
        {'name': 'empty', 'url': ''},
        {'name': 'wrong', 'url': 7},
        'text',
      ];

      final artist = await _artist(harness);

      expect(artist.links.map((link) => link.name), ['good', 'plain']);
    });

    test('keep a rating only when it is above zero', () async {
      final harness = Harness();
      byId(harness.server.artists, 1)['ratings'] = {'votes': 0, 'value': 0};

      expect((await _artist(harness)).ratings, isEmpty);

      byId(harness.server.artists, 1)['ratings'] = {'value': 7.5};
      final rating = (await _artist(harness)).ratings.single;
      expect(rating.value, 7.5);
      expect(rating.votes, isNull);
    });

    test('name the next album when the server sends one', () async {
      final harness = Harness();
      byId(harness.server.artists, 1)['nextAlbum'] = {
        'title': 'Coming',
        'releaseDate': '2031-05-20T00:00:00Z',
      };

      final artist = await _artist(harness);

      expect(artist.nextAlbumTitle, 'Coming');
      expect(artist.nextAlbum, DateTime.utc(2031, 5, 20));
    });
  });

  group('the albums of an artist', () {
    test('carry the tracks of the statistics', () async {
      final harness = Harness();

      final albums = await ok(harness.library.children(artistRef(1)));

      for (final item in albums) {
        final album = item as Album;
        final stats = _object(
          byId(harness.server.albums, album.ref.remoteId)['statistics'],
        );
        expect(album.trackFileCount, stats['trackFileCount']);
        expect(album.trackCount, stats['trackCount']);
        expect(album.totalTrackCount, stats['totalTrackCount']);
      }
    });

    test('name the secondary types the server recorded', () async {
      final harness = Harness();
      final recorded = records('album_secondary_types');
      for (final record in recorded) {
        record['artistId'] = 1;
      }
      harness.server.albums
        ..clear()
        ..addAll(recorded);

      final albums = {
        for (final item in await ok(harness.library.children(artistRef(1))))
          item.ref.remoteId: item as Album,
      };

      for (final record in recorded) {
        expect(
          albums[record['id']]!.secondaryTypes,
          record['secondaryTypes'],
          reason: '${record['id']}',
        );
      }
      expect(albums.values.expand((album) => album.secondaryTypes).toSet(), {
        'Live',
        'Compilation',
        'Remix',
      });
    });

    test(
      'have no secondary type when the server sends none or a blank',
      () async {
        final harness = Harness();
        byId(harness.server.albums, 1)['secondaryTypes'] = ['', ' Live ', 3];
        byId(harness.server.albums, 2).remove('secondaryTypes');

        final albums = {
          for (final item in await ok(harness.library.children(artistRef(1))))
            item.ref.remoteId: item as Album,
        };

        expect(albums[1]!.secondaryTypes, ['Live']);
        expect(albums[2]!.secondaryTypes, isEmpty);
      },
    );
  });
}

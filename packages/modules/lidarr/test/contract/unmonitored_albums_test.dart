import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../allow_list.dart';
import 'support.dart';

Harness _library() {
  final harness = Harness();
  harness.server.albums
    ..clear()
    ..addAll([
      for (final (index, record) in records('album_library').indexed)
        {...record, 'monitored': index.isEven},
    ]);
  return harness;
}

UnmonitoredAlbums _unmonitored(Harness harness) =>
    harness.library as UnmonitoredAlbums;

void main() {
  group('albums you do not monitor', () {
    test(
      'lists exactly the albums of the library that are not monitored',
      () async {
        final harness = _library();
        final raw = harness.server.albums;
        final expected = {
          for (final record in raw)
            if (record['monitored'] != true) record['id']! as int,
        };

        final albums = await ok(_unmonitored(harness).unmonitoredAlbums());

        expect({for (final album in albums) album.ref.remoteId}, expected);
        expect(expected, isNotEmpty);
        expect(expected.length, lessThan(raw.length));
        expect(albums.every((album) => !album.monitored), isTrue);
      },
    );

    test('carries the artist, the title and the release date', () async {
      final harness = _library();
      final raw = records('album_library');

      final albums = await ok(_unmonitored(harness).unmonitoredAlbums());

      final first = albums.first;
      final record = byId(raw, first.ref.remoteId);
      expect(first.title, record['title']);
      expect(first.parent?.remoteId, record['artistId']);
      expect(
        first.releaseDate,
        DateTime.parse(record['releaseDate']! as String),
      );
    });

    test('asks for the whole album list once and writes nothing', () async {
      final harness = _library();

      await ok(_unmonitored(harness).unmonitoredAlbums());

      final reads = harness.server.requests;
      expect(reads, hasLength(1));
      expect(reads.single.method, HttpMethod.get);
      expect(reads.single.path, 'api/v1/album');
      expect(reads.single.query, anyOf(isNull, isEmpty));
      expect(harness.server.writes, isEmpty);
      expect(allowList.permits(reads.single), isTrue);
    });

    test('a failed read is the failure, not an empty list', () async {
      final harness = _library();
      harness.server.overrides['album'] = const Err(
        HttpError(ServerError(statusCode: 500)),
      );

      expect(
        await failureOf(_unmonitored(harness).unmonitoredAlbums()),
        isA<ServerError>(),
      );
    });

    test('an answer that is not a list of albums is malformed', () async {
      final harness = _library();
      harness.server.overrides['album'] = FakeLidarr.body('{"albums":[]}');

      expect(
        await failureOf(_unmonitored(harness).unmonitoredAlbums()),
        isA<MalformedResponse>(),
      );
    });

    test(
      'an answer over the size the app accepts is said as too large',
      () async {
        final harness = _library();
        harness.server.overrides['album'] = const Err(
          HttpError(MalformedResponse(tooLarge: true)),
        );

        final failure = await failureOf(
          _unmonitored(harness).unmonitoredAlbums(),
        );

        expect(failure, isA<MalformedResponse>());
        expect((failure as MalformedResponse).tooLarge, isTrue);
      },
    );

    test('reads a synthetic library of 6000 albums', () async {
      final harness = _library();
      final raw = records('album_library');
      harness.server.albums
        ..clear()
        ..addAll([
          for (var i = 0; i < 6000; i++)
            {...raw[i % raw.length], 'id': i + 1, 'monitored': i.isEven},
        ]);

      final albums = await ok(_unmonitored(harness).unmonitoredAlbums());

      expect(albums, hasLength(3000));
      expect(harness.server.requests, hasLength(1));
    });

    test('a library with no album has none', () async {
      final harness = _library();
      harness.server.albums.clear();

      expect(await ok(_unmonitored(harness).unmonitoredAlbums()), isEmpty);
    });
  });
}

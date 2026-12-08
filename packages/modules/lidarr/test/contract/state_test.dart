import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _future = '2999-01-01T00:00:00Z';

Future<Map<int, ItemState>> _albums(Harness harness, [int artist = 1]) async =>
    {
      for (final item in await ok(harness.library.children(artistRef(artist))))
        item.ref.remoteId: item.state,
    };

Future<Map<int, ItemState>> _artists(Harness harness) async => {
  for (final item in await ok(harness.library.list()))
    item.ref.remoteId: item.state,
};

Future<Map<int, ItemState>> _tracks(Harness harness, int album) async => {
  for (final item in await ok(harness.library.children(albumRef(album))))
    item.ref.remoteId: item.state,
};

Future<Map<int, ItemState>> _wanted(Harness harness) async => {
  for (final item in (await ok(harness.wanted.missing())).items)
    item.ref.remoteId: item.state,
};

Future<Map<int, ItemState>> _calendar(Harness harness) async => {
  for (final event in await ok(
    harness.calendar.events(DateTime.utc(1994), DateTime.utc(3000)),
  ))
    event.itemRef.remoteId: event.state,
};

Harness _idle() => Harness()..server.queue.clear();

Harness _only(Set<int> entries, {bool healthy = false}) {
  final harness = Harness();
  keepQueue(harness.server, entries);
  if (healthy) {
    for (final entry in harness.server.queue) {
      makeHealthy(entry);
    }
  }
  return harness;
}

void _announce(Map<String, Object?> album, {int? tracks}) {
  album['releaseDate'] = _future;
  if (tracks != null) {
    album['statistics'] = {
      ...album['statistics']! as Map<String, Object?>,
      'trackCount': tracks,
    };
  }
}

void _artistWithoutFiles(Map<String, Object?> artist) {
  artist['statistics'] = {
    ...artist['statistics']! as Map<String, Object?>,
    'trackFileCount': 0,
    'sizeOnDisk': 0,
  };
}

Map<String, Object?> _lastAlbum(Harness harness) =>
    byId(harness.server.artists, 1)['lastAlbum']! as Map<String, Object?>;

void _upcoming(Harness harness) {
  final artist = byId(harness.server.artists, 1);
  artist['nextAlbum'] = {..._lastAlbum(harness), 'releaseDate': _future};
  artist['lastAlbum'] = null;
}

void main() {
  group('an album that has not come out', () {
    test('reads unreleased though the server lists its tracks', () async {
      final harness = _idle();
      final raw = byId(harness.server.albums, 3);
      _announce(raw);

      expect((raw['statistics']! as Map<String, Object?>)['trackCount'], 23);
      expect((await _albums(harness))[3], ItemState.unreleased);
    });

    test('reads missing once it is out, with no tracks listed', () async {
      final harness = _idle();
      final raw = byId(harness.server.albums, 3);
      raw['statistics'] = {
        ...raw['statistics']! as Map<String, Object?>,
        'trackCount': 0,
      };

      expect((await _albums(harness))[3], ItemState.missing);
    });

    test('with files reads downloaded, not unreleased', () async {
      final harness = _idle();
      _announce(byId(harness.server.albums, 2));

      expect((await _albums(harness))[2], ItemState.downloaded);
    });

    test('unmonitored reads unmonitored', () async {
      final harness = _idle();
      _announce(byId(harness.server.albums, 4), tracks: 19);

      expect((await _albums(harness, 2))[4], ItemState.unmonitored);
    });

    test('is out on the day written, and not the day before', () async {
      final today = DateTime.now().toLocal();
      final tomorrow = DateTime(today.year, today.month, today.day + 1);
      for (final (day, state) in [
        (DateTime(today.year, today.month, today.day), ItemState.missing),
        (tomorrow, ItemState.unreleased),
      ]) {
        final harness = _idle();
        byId(harness.server.albums, 3)['releaseDate'] = writtenDay(day);

        expect((await _albums(harness))[3], state, reason: '$day');
      }
    });

    test('reads unreleased in Wanted and on the calendar', () async {
      final harness = _idle();
      _announce(byId(harness.server.wantedMissing, 3));
      _announce(byId(harness.server.calendar, 3));

      expect((await _wanted(harness))[3], ItemState.unreleased);
      expect((await _calendar(harness))[3], ItemState.unreleased);
    });

    test('reads unreleased when read by itself', () async {
      final harness = _idle();
      _announce(byId(harness.server.albums, 3));

      final found = await ok(harness.library.item(albumRef(3)));

      expect(found.state, ItemState.unreleased);
    });

    test('keeps its state in what was saved', () async {
      final harness = _idle();
      _announce(byId(harness.server.albums, 3));
      await _albums(harness);

      harness.server.goOffline();
      final saved = await ok(harness.library.cachedChildren(artistRef(1)));

      expect(
        {for (final item in saved!.value) item.ref.remoteId: item.state}[3],
        ItemState.unreleased,
      );
    });

    test('has tracks that read unreleased until they have a file', () async {
      final harness = _idle();
      _announce(byId(harness.server.albums, 2));
      byId(harness.server.tracks, 188)['hasFile'] = false;

      final states = await _tracks(harness, 2);

      expect(states[188], ItemState.unreleased);
      expect(states.values.toSet(), {
        ItemState.unreleased,
        ItemState.downloaded,
      });
    });
  });

  group('an artist', () {
    test('whose albums are all unreleased reads unreleased', () async {
      final harness = _idle();
      final raw = byId(harness.server.artists, 1);
      _artistWithoutFiles(raw);
      _upcoming(harness);

      expect((await _artists(harness))[1], ItemState.unreleased);
    });

    test('with an album out and one to come reads by its files', () async {
      final harness = _idle();
      final raw = byId(harness.server.artists, 1);
      _artistWithoutFiles(raw);
      raw['nextAlbum'] = {..._lastAlbum(harness), 'releaseDate': _future};

      expect((await _artists(harness))[1], ItemState.missing);
    });

    test(
      'that wants no track yet and has one to come reads unreleased',
      () async {
        final harness = _idle();
        final raw = byId(harness.server.artists, 1);
        _artistWithoutFiles(raw);
        raw['statistics'] = {
          ...raw['statistics']! as Map<String, Object?>,
          'trackCount': 0,
        };
        raw['nextAlbum'] = {..._lastAlbum(harness), 'releaseDate': _future};

        expect((await _artists(harness))[1], ItemState.unreleased);
      },
    );

    test('that wants no track and has none to come reads missing', () async {
      final harness = _idle();
      final raw = byId(harness.server.artists, 1);
      _artistWithoutFiles(raw);
      raw['statistics'] = {
        ...raw['statistics']! as Map<String, Object?>,
        'trackCount': 0,
      };

      expect((await _artists(harness))[1], ItemState.missing);
    });

    test('with an album to come and files reads partial', () async {
      final harness = _idle();
      _upcoming(harness);

      expect((await _artists(harness))[1], ItemState.partial);
    });

    test('reads unreleased when read by itself', () async {
      final harness = _idle();
      _artistWithoutFiles(byId(harness.server.artists, 1));
      _upcoming(harness);

      final found = await ok(harness.library.item(artistRef(1)));

      expect(found.state, ItemState.unreleased);
    });
  });

  group('the queue of an album', () {
    test('a download that cannot be imported needs attention', () async {
      final harness = _only({failedImportEntry});

      expect((await _albums(harness))[1], ItemState.needsAttention);
      expect((await _albums(harness))[3], ItemState.missing);
    });

    test('a stalled download needs attention', () async {
      final harness = _only({stalledEntry});

      expect((await _albums(harness))[1], ItemState.needsAttention);
    });

    test('a healthy download is downloading', () async {
      final harness = _only({stalledEntry}, healthy: true);

      expect((await _albums(harness))[1], ItemState.downloading);
    });

    test('a transfer beside a blocked entry shows downloading', () async {
      final harness = _only({stalledEntry, failedImportEntry});
      makeHealthy(byId(harness.server.queue, stalledEntry));

      expect((await _albums(harness))[1], ItemState.downloading);
    });

    test('an entry of another album changes nothing here', () async {
      final harness = _only({otherAlbumEntry});

      final states = await _albums(harness);

      expect(states[1], ItemState.partial);
      expect(states[3], ItemState.needsAttention);
    });

    test('an entry no album matches changes nothing', () async {
      final harness = _only({366718722});

      expect((await _albums(harness))[1], ItemState.partial);
      expect((await _artists(harness))[1], ItemState.partial);
    });

    test('beats unreleased and downloaded', () async {
      final harness = _only({stalledEntry});
      _announce(byId(harness.server.albums, 1));
      expect((await _albums(harness))[1], ItemState.needsAttention);

      final healthy = _only({stalledEntry}, healthy: true);
      expect((await _albums(healthy))[2], ItemState.downloaded);
      byId(healthy.server.queue, stalledEntry)['albumId'] = 2;
      expect((await _albums(healthy))[2], ItemState.downloading);
    });

    test('reads the same in Wanted, on the calendar and by itself', () async {
      for (final (entries, healthy, state) in [
        ({failedImportEntry}, false, ItemState.needsAttention),
        ({stalledEntry}, false, ItemState.needsAttention),
        ({stalledEntry}, true, ItemState.downloading),
      ]) {
        final harness = _only(entries, healthy: healthy);

        expect((await _wanted(harness))[1], state);
        expect((await _calendar(harness))[1], state);
        expect((await ok(harness.library.item(albumRef(1)))).state, state);
      }
    });

    test('colours the tracks without a file the same way', () async {
      final attention = await _tracks(_only({failedImportEntry}), 1);
      final moving = await _tracks(_only({stalledEntry}, healthy: true), 1);

      expect(attention.values.toSet(), {
        ItemState.needsAttention,
        ItemState.downloaded,
      });
      expect(moving.values.toSet(), {
        ItemState.downloading,
        ItemState.downloaded,
      });
    });
  });

  group('the queue of an artist', () {
    test('takes the worst entry of its albums', () async {
      for (final (entries, healthy, state) in [
        ({failedImportEntry}, false, ItemState.needsAttention),
        ({stalledEntry, otherAlbumEntry}, false, ItemState.needsAttention),
        ({stalledEntry}, true, ItemState.downloading),
      ]) {
        final harness = _only(entries, healthy: healthy);

        expect((await _artists(harness))[1], state);
        expect((await ok(harness.library.item(artistRef(1)))).state, state);
      }
    });

    test(
      'a transfer in one album outranks a blocked entry in another',
      () async {
        final harness = _only({
          stalledEntry,
          failedImportEntry,
          otherAlbumEntry,
        });
        makeHealthy(byId(harness.server.queue, otherAlbumEntry));

        expect((await _artists(harness))[1], ItemState.downloading);
      },
    );

    test('is found by the library filter for needing attention', () async {
      final harness = _only({failedImportEntry});

      final needing = [
        for (final item in await ok(harness.library.list()))
          if (item.state == ItemState.needsAttention) item.ref,
      ];

      expect(needing, [artistRef(1)]);
    });

    test('keeps its state in what was saved', () async {
      final harness = _only({failedImportEntry});
      await _artists(harness);

      harness.server.goOffline();
      final saved = await ok(harness.library.cachedList());

      expect(
        {for (final item in saved!.value) item.ref.remoteId: item.state}[1],
        ItemState.needsAttention,
      );
    });
  });
}

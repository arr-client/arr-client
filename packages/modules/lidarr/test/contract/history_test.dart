import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Map<String, Object?> _event(String type) =>
    pageRecords('activity_history')
        .firstWhere((record) => record['eventType'] == type);

Future<Map<int, HistoryEvent>> _history(
  Harness harness, {
  MediaTarget? target,
}) async => {
  for (final event in (await ok(harness.history.history(target: target))).items)
    event.id: event,
};

void main() {
  group('history', () {
    test('one page of everything, newest first', () async {
      final harness = Harness();

      final page = await ok(harness.history.history());

      final request = harness.server.requests.single;
      expect(request.path, 'api/v1/history');
      expect(request.query['page'], ['1']);
      expect(request.query['sortKey'], ['date']);
      expect(request.query['sortDirection'], ['descending']);
      expect(page.page, 1);
      expect(page.hasMore, isFalse);
      expect(page.items.map((event) => event.id), [
        for (final r in pageRecords('activity_history')) r['id'],
      ]);
    });

    for (final (word, type) in [
      ('grabbed', HistoryEventType.grabbed),
      ('trackFileImported', HistoryEventType.imported),
      ('downloadFailed', HistoryEventType.failed),
      ('trackFileDeleted', HistoryEventType.deleted),
      ('albumImportIncomplete', HistoryEventType.importIncomplete),
      ('downloadImported', HistoryEventType.downloadImported),
    ]) {
      test('$word is ${type.name}', () async {
        final raw = _event(word);

        final event = (await _history(Harness()))[raw['id']]!;

        expect(event.eventType, type);
        expect(event.itemRef, albumRef(raw['albumId']! as int));
        expect(event.date, DateTime.parse(raw['date']! as String));
        expect(event.sourceTitle, raw['sourceTitle']);
        expect(event.downloadId, raw['downloadId']);
      });
    }

    test('asks for the artist and the album of each event', () async {
      final harness = Harness();

      await _history(harness);

      final query = harness.server.requests.single.query;
      expect(query['includeArtist'], ['true']);
      expect(query['includeAlbum'], ['true']);
    });

    test('names the artist and album of each event', () async {
      final events = await _history(Harness());

      for (final raw in pageRecords('activity_history')) {
        final artist = raw['artist']! as Map<String, Object?>;
        final album = raw['album']! as Map<String, Object?>;
        expect(
          events[raw['id']]!.seriesTitle,
          '${artist['artistName']} - ${album['title']}',
        );
      }
    });

    test('reads the cover and the disc of the embedded album of each event, '
        'with no further request', () async {
      final harness = Harness();

      final events = await _history(harness);

      expect(harness.server.requests, hasLength(1));
      for (final raw in pageRecords('activity_history')) {
        final album = raw['album']! as Map<String, Object?>;
        final wire = (album['images']! as List<Object?>)
            .cast<Map<String, Object?>>();
        final images = events[raw['id']]!.images;
        expect(images.map((image) => image.type.name), [
          for (final image in wire)
            image['coverType'] == 'cover' ? 'cover' : 'other',
        ]);
        expect(images.map((image) => image.remoteUrl.toString()), [
          for (final image in wire) image['remoteUrl'],
        ]);
        expect(
          images.where((image) => image.type == MediaImageType.cover),
          hasLength(1),
        );
      }
    });

    test('an event whose album has no image gives none (an edited copy of a '
        'recorded event)', () async {
      final harness = Harness();
      final raw = harness.server.history.first;
      (raw['album']! as Map<String, Object?>)['images'] = <Object?>[];

      final event = (await _history(harness))[raw['id']]!;

      expect(event.images, isEmpty);
    });

    test('an event with no album gives no image (an edited copy of a '
        'recorded event)', () async {
      final harness = Harness();
      final raw = harness.server.history.first..remove('album');

      final event = (await _history(harness))[raw['id']]!;

      expect(event.images, isEmpty);
    });

    test('an event of an artist alone names no album', () async {
      final harness = Harness();
      final raw = harness.server.history.first..remove('album');

      final event = (await _history(harness))[raw['id']]!;

      expect(event.seriesTitle, isNull);
    });

    test('an event without its artist and album names nothing', () async {
      final harness = Harness();
      final raw = harness.server.history.first
        ..remove('artist')
        ..remove('album');

      final event = (await _history(harness))[raw['id']]!;

      expect(event.seriesTitle, isNull);
      expect(event.sourceTitle, raw['sourceTitle']);
    });

    test('trackFileRenamed is renamed', () async {
      final harness = Harness();
      final raw = harness.server.history.first
        ..['eventType'] = 'trackFileRenamed';

      final event = (await _history(harness))[raw['id']]!;

      expect(event.eventType, HistoryEventType.renamed);
    });

    test('keeps no address of an indexer', () async {
      final harness = Harness();
      final id = _event('grabbed')['id']! as int;
      byId(harness.server.history, id)['data'] = {
        'indexer': 'Example',
        'downloadUrl': 'https://indexer.example/get?apikey=SECRET',
        'nzbInfoUrl': 'https://indexer.example/info/1',
      };

      final event = (await _history(harness))[id]!;

      expect(event.details, {'indexer': 'Example'});
    });

    test('of an album', () async {
      final harness = Harness();

      final events = await _history(harness, target: album(2));

      final request = harness.server.requests.single;
      expect(request.path, 'api/v1/history');
      expect(request.query['albumId'], ['2']);
      expect(request.query['includeArtist'], ['true']);
      expect(request.query['includeAlbum'], ['true']);
      expect(
        events.values.map((event) => event.seriesTitle),
        everyElement(isNotNull),
      );
      expect(events.keys, [
        for (final r in pageRecords('activity_history'))
          if (r['albumId'] == 2) r['id'],
      ]);
    });

    test('of an artist, whole, as the first page', () async {
      final harness = Harness();

      final page = await ok(harness.history.history(target: artist()));
      final next = await ok(harness.history.history(target: artist(), page: 2));

      expect(harness.asked, [line(HttpMethod.get, 'history/artist')]);
      expect(harness.server.requests.single.query, {
        'artistId': ['1'],
        'includeArtist': ['true'],
        'includeAlbum': ['true'],
      });
      expect(
        page.items.map((event) => event.seriesTitle),
        everyElement(isNotNull),
      );
      expect(page.items, hasLength(harness.server.history.length));
      expect(page.hasMore, isFalse);
      expect(next.items, isEmpty);
    });

    test('is of artists and albums only', () async {
      final harness = Harness();

      await expectProgrammingError(
        () => harness.history.history(target: movie),
      );

      expect(harness.server.requests, isEmpty);
    });
  });

  test('marks a grab as failed', () async {
    final harness = Harness();
    final id = _event('grabbed')['id']! as int;

    await ok(harness.history.markFailed(id));

    expect(harness.asked, [line(HttpMethod.post, 'history/failed/$id')]);
  });

  for (final MapEntry(key: cause, value: (answer, expected))
      in writeFailures.entries) {
    test('$cause is reported and marking is sent once', () async {
      final harness = Harness()..server.writeAnswer = answer;

      final failure = await failureOf(harness.history.markFailed(1));

      expect(failure.runtimeType, expected);
      expect(harness.server.requests, hasLength(1));
    });
  }

  group('events since', () {
    test('asks since the server time given, newest first', () async {
      final harness = Harness();
      final since = DateTime.parse(_event('downloadFailed')['date']! as String);

      final events = await ok(harness.history.eventsSince(since));

      expect(harness.asked, [line(HttpMethod.get, 'history/since')]);
      final query = harness.server.requests.single.query;
      expect(DateTime.parse(query['date']!.single), since);
      expect(query.containsKey('eventType'), isFalse);
      final expected = records('activity_history_since')
          .where((r) => !DateTime.parse(r['date']! as String).isBefore(since))
          .map((r) => r['id']);
      expect(events.map((event) => event.id), unorderedEquals(expected));
      for (var i = 1; i < events.length; i++) {
        expect(events[i].date.isAfter(events[i - 1].date), isFalse);
      }
      expect(
        events.map((event) => event.eventType),
        containsAll([HistoryEventType.failed, HistoryEventType.grabbed]),
      );
    });
  });

  group('blocklist', () {
    test('one page, newest first', () async {
      final harness = Harness();
      final raw = pageRecords('activity_blocklist').single;

      final page = await ok(harness.history.blocklist());

      final request = harness.server.requests.single;
      expect(request.path, 'api/v1/blocklist');
      expect(request.query['page'], ['1']);
      expect(request.query['sortKey'], ['date']);
      expect(request.query['sortDirection'], ['descending']);
      expect(page.hasMore, isFalse);
      final entry = page.items.single;
      expect(entry.id, raw['id']);
      expect(entry.sourceTitle, raw['sourceTitle']);
      expect(entry.date, DateTime.parse(raw['date']! as String));
      expect(entry.quality?.name, 'FLAC');
      expect(entry.reason, raw['message']);
      expect(entry.itemRef, albumRef(1));
    });

    test('names the artist of the entry', () async {
      final raw = pageRecords('activity_blocklist').single;
      final artist = raw['artist']! as Map<String, Object?>;

      final entry = (await ok(Harness().history.blocklist())).items.single;

      expect(entry.seriesTitle, artist['artistName']);
    });

    test('an entry of several albums names the artist', () async {
      final harness = Harness();
      harness.server.blocklist.single['albumIds'] = [1, 2];

      final entry = (await ok(harness.history.blocklist())).items.single;

      expect(entry.itemRef, artistRef(1));
    });

    test('removes one entry', () async {
      final harness = Harness();

      await ok(harness.history.unblock([3]));

      expect(harness.asked, [line(HttpMethod.delete, 'blocklist/3')]);
    });

    test('removes several entries at once', () async {
      final harness = Harness();

      await ok(harness.history.unblock([3, 4]));

      expect(harness.asked, [line(HttpMethod.delete, 'blocklist/bulk')]);
      expect(sentBody(harness.server.writes.single), {
        'ids': [3, 4],
      });
    });

    test('of no entries sends nothing', () async {
      final harness = Harness();

      await ok(harness.history.unblock([]));

      expect(harness.server.requests, isEmpty);
    });
  });
}

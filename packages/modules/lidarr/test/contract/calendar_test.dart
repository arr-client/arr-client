import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

final _from = DateTime.utc(1994);
final _to = DateTime.utc(2009);

Future<Map<ItemRef, CalendarEvent>> _events(Harness harness) async => {
  for (final event in await ok(harness.calendar.events(_from, _to)))
    event.itemRef: event,
};

Map<String, Object?> _latestImport(int album) =>
    pageRecords('overview_history_imports')
        .firstWhere((record) => record['albumId'] == album);

void main() {
  group('events', () {
    test('the monitored albums released in the range, by date', () async {
      final harness = Harness();

      final events = await ok(harness.calendar.events(_from, _to));

      expect(events.map((event) => event.itemRef), [
        albumRef(2),
        albumRef(1),
        albumRef(3),
      ]);
      final request = harness.server.requests.singleWhere(
        (request) => request.path == 'api/v1/calendar',
      );
      expect(request.query['includeArtist'], ['true']);
      expect(request.query['unmonitored'], anyOf(isNull, ['false']));
      expect(
        DateTime.parse(request.query['start']!.single).isBefore(_to),
        true,
      );
      expect(DateTime.parse(request.query['end']!.single).isAfter(_from), true);
    });

    test('maps a release with its artist', () async {
      final harness = Harness();
      final raw = byId(records('overview_calendar'), 2);
      final artist = raw['artist']! as Map<String, Object?>;

      final event = (await _events(harness))[albumRef(2)]!;

      final written = DateTime.parse(raw['releaseDate']! as String);
      expect(event.date, DateTime(written.year, written.month, written.day));
      expect(event.dateKind, CalendarDateKind.releaseDate);
      expect(event.title, contains(raw['title']! as String));
      expect(event.title, contains(artist['artistName']! as String));
    });

    test('carries the cover of the album', () async {
      final raw = byId(records('overview_calendar'), 2);

      final event = (await _events(Harness()))[albumRef(2)]!;

      expect(event.images.map((image) => image.type), [
        MediaImageType.cover,
        MediaImageType.other,
      ]);
      expect(event.images, hasLength((raw['images']! as List).length));
    });

    test('keeps a release on the day written, in any time zone', () async {
      final harness = Harness();
      byId(harness.server.calendar, 2)['releaseDate'] = '2003-03-05T00:00:00Z';

      final event = (await _events(harness))[albumRef(2)]!;

      expect(event.date, DateTime(2003, 3, 5));
    });

    test('keeps only the releases of the range', () async {
      final events = await ok(
        Harness().calendar.events(DateTime(1997, 9, 29), DateTime(2008, 4, 8)),
      );

      expect(events.map((event) => event.itemRef), [albumRef(1)]);
    });

    test('states follow the statistics and the queue', () async {
      final queued = await _events(Harness());
      final idle = await _events(Harness()..server.queue.clear());

      expect(queued[albumRef(1)]!.state, ItemState.needsAttention);
      expect(queued[albumRef(2)]!.state, ItemState.downloaded);
      expect(idle[albumRef(1)]!.state, ItemState.partial);
      expect(idle[albumRef(3)]!.state, ItemState.missing);
    });

    test('fail when the queue cannot be read', () async {
      final harness = Harness();
      harness.server.overrides['queue'] = FakeLidarr.body('', status: 500);

      expect(
        await failureOf(harness.calendar.events(_from, _to)),
        isA<ServerError>(),
      );
    });

    test('skip an album without a release date', () async {
      final harness = Harness();
      byId(harness.server.calendar, 2).remove('releaseDate');

      expect((await _events(harness)).keys, isNot(contains(albumRef(2))));
    });
  });

  group('unmonitored albums', () {
    final from = DateTime.utc(1980);

    Harness recorded() {
      final harness = Harness();
      harness.server.calendar
        ..clear()
        ..addAll(records('overview_calendar_with_unmonitored'));
      harness.server.queue.clear();
      return harness;
    }

    test('are asked for only when chosen', () async {
      final harness = recorded();

      await ok(harness.calendar.events(from, _to));
      await ok(harness.calendar.events(from, _to, unmonitored: true));

      final asked = [
        for (final request in harness.server.requests)
          if (request.path == 'api/v1/calendar') request.query,
      ];
      expect(asked.first, isNot(contains('unmonitored')));
      expect(asked.last['unmonitored'], ['true']);
      expect(asked.last['includeArtist'], ['true']);
    });

    test('come only when chosen, those of an artist too', () async {
      final harness = recorded();

      final monitored = await ok(harness.calendar.events(from, _to));
      final every = await ok(
        harness.calendar.events(from, _to, unmonitored: true),
      );

      expect(monitored.map((event) => event.itemRef), [
        for (final record in records('overview_calendar_monitored_only'))
          albumRef(record['id']! as int),
      ]);
      expect(every.map((event) => event.itemRef), [
        for (final id in [5, 4, 2, 1, 3]) albumRef(id),
      ]);
    });

    test('read Unmonitored, by the album or by its artist', () async {
      final every = await ok(
        recorded().calendar.events(from, _to, unmonitored: true),
      );

      expect(
        {for (final event in every) event.itemRef: event.state},
        {
          albumRef(5): ItemState.unmonitored,
          albumRef(4): ItemState.unmonitored,
          albumRef(2): ItemState.unmonitored,
          albumRef(1): ItemState.missing,
          albumRef(3): ItemState.missing,
        },
      );
    });

    test('stay Downloaded when the files are there', () async {
      final harness = Harness();
      final artist =
          byId(harness.server.calendar, 2)['artist']! as Map<String, Object?>;
      artist['monitored'] = false;

      final events = await ok(
        harness.calendar.events(_from, _to, unmonitored: true),
      );

      expect(
        events.singleWhere((event) => event.itemRef == albumRef(2)).state,
        ItemState.downloaded,
      );
    });
  });

  group('recently added', () {
    test('asks for imports with their artist and album', () async {
      final harness = Harness();

      await ok(harness.calendar.recentlyAdded());

      expect(harness.asked, [line(HttpMethod.get, 'history')]);
      final query = harness.server.requests.single.query;
      expect(query['eventType'], ['3']);
      expect(query['includeArtist'], ['true']);
      expect(query['includeAlbum'], ['true']);
      expect(query['sortDirection'], ['descending']);
    });

    test('each album with its cover', () async {
      final items = await ok(Harness().calendar.recentlyAdded());

      expect(items, isNotEmpty);
      for (final item in items) {
        expect(item.images.map((image) => image.type), [
          MediaImageType.cover,
          MediaImageType.other,
        ]);
      }
    });

    test('each album once, with its latest import', () async {
      final items = await ok(Harness().calendar.recentlyAdded());

      expect(items.map((item) => item.itemRef), [albumRef(1), albumRef(2)]);
      for (final (index, id) in [1, 2].indexed) {
        final raw = _latestImport(id);
        final item = items[index];
        expect(item.importedAt, DateTime.parse(raw['date']! as String));
        expect(
          item.title,
          contains((raw['album']! as Map<String, Object?>)['title']! as String),
        );
        expect(
          item.title,
          contains(
            (raw['artist']! as Map<String, Object?>)['artistName']! as String,
          ),
        );
        expect(
          item.quality?.name,
          ((raw['quality']! as Map<String, Object?>)['quality']!
              as Map<String, Object?>)['name'],
        );
      }
    });
  });

  group('imported on a day', () {
    test('of the local day of the recorded imports', () async {
      final harness = Harness();
      final raw = _latestImport(2);
      final day = DateTime.parse(raw['date']! as String).toLocal();

      final items = await ok(harness.calendar.importedOn(day));

      expect(harness.asked, [line(HttpMethod.get, 'history/since')]);
      final query = harness.server.requests.single.query;
      expect(query['eventType'], ['3']);
      expect(query['includeArtist'], ['true']);
      expect(query['includeAlbum'], ['true']);
      expect(items.map((item) => item.itemRef), contains(albumRef(2)));
      expect(
        items.map((item) => item.itemRef).toSet(),
        hasLength(items.length),
      );
    });

    test('with the cover of each album', () async {
      final harness = Harness();
      final day = DateTime.parse(_latestImport(2)['date']! as String).toLocal();

      final items = await ok(harness.calendar.importedOn(day));

      expect(items, isNotEmpty);
      for (final item in items) {
        expect(item.images, isNotEmpty);
      }
    });

    test('nothing of a day without imports', () async {
      expect(
        await ok(Harness().calendar.importedOn(DateTime(2020, 1, 1))),
        isEmpty,
      );
    });

    test('ignores events that are no import of a file', () async {
      final harness = Harness();
      final others = harness.server.historySince
          .where((record) => record['eventType'] == 'downloadImported')
          .toList();
      harness.server.overrides['history/since'] = FakeLidarr.body(
        jsonEncode(others),
      );
      final day = DateTime.parse(others.first['date']! as String).toLocal();

      expect(await ok(harness.calendar.importedOn(day)), isEmpty);
    });
  });
}

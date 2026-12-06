import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'library_support.dart';
import 'overview_support.dart';

Harness _harness([List<Map<String, Object?>>? movies]) =>
    Harness()..serve('calendar', movies ?? fixture('overview_calendar'));

final _from = DateTime(2000);
final _to = DateTime(2028);

Future<List<CalendarEvent>> _events(
  Harness harness, {
  DateTime? from,
  DateTime? to,
}) => succeed(harness.calendar.events(from ?? _from, to ?? _to));

Map<String, Object?> _movie(int id) => recorded('overview_calendar', id);

Map<String, Object?> _undated([Map<String, Object?> changes = const {}]) => {
  ..._movie(1)
    ..remove('inCinemas')
    ..remove('digitalRelease')
    ..remove('physicalRelease')
    ..remove('releaseDate'),
  ...changes,
};

(int, CalendarDateKind, DateTime) _summary(CalendarEvent event) =>
    (event.itemRef.remoteId, event.dateKind, event.date);

const _cinema = CalendarDateKind.inCinemas;
const _digital = CalendarDateKind.digitalRelease;
const _physical = CalendarDateKind.physicalRelease;

final _recorded = [
  (4, _cinema, DateTime(2008, 4, 10)),
  (4, _digital, DateTime(2008, 4, 10)),
  (7, _cinema, DateTime(2015, 9, 30)),
  (7, _digital, DateTime(2015, 12, 22)),
  (7, _physical, DateTime(2016, 1, 12)),
  (5, _cinema, DateTime(2016, 11, 10)),
  (5, _physical, DateTime(2017, 2, 14)),
  (5, _digital, DateTime(2017, 4, 7)),
  (6, _cinema, DateTime(2017, 10, 4)),
  (6, _digital, DateTime(2017, 12, 26)),
  (6, _physical, DateTime(2018, 1, 16)),
  (1, _cinema, DateTime(2021, 9, 15)),
  (1, _digital, DateTime(2021, 10, 21)),
  (1, _physical, DateTime(2021, 12, 22)),
  (2, _cinema, DateTime(2024, 2, 27)),
  (2, _digital, DateTime(2024, 4, 15)),
  (2, _physical, DateTime(2024, 5, 14)),
  (3, _cinema, DateTime(2026, 12, 15)),
];

void main() {
  test('asks for the calendar once, around the window, in UTC', () async {
    final harness = _harness();
    final from = DateTime(2026, 9, 14);
    final to = DateTime(2026, 9, 21);

    await _events(harness, from: from, to: to);

    final request = harness.asked('calendar').single;
    expect(request.method, HttpMethod.get);
    expect(request.body, isNull);
    final start = request.query['start']!.single;
    final end = request.query['end']!.single;
    expect(start, endsWith('Z'));
    expect(end, endsWith('Z'));
    expect(DateTime.parse(start).isBefore(from), isTrue);
    expect(DateTime.parse(end).isAfter(to), isTrue);
    expect(
      harness.server.requests.map((r) => r.path).toSet(),
      everyElement(anyOf('api/v3/calendar', 'api/v3/queue')),
    );
    expect(harness.server.requests.map((r) => r.method).toSet(), {
      HttpMethod.get,
    });
  });

  group('unmonitored movies', () {
    Future<ServiceRequest> asked({required bool unmonitored}) async {
      final harness = _harness();
      await succeed(
        harness.calendar.events(_from, _to, unmonitored: unmonitored),
      );
      return harness.asked('calendar').single;
    }

    test('are asked for only when chosen', () async {
      expect((await asked(unmonitored: true)).query['unmonitored'], ['true']);
      expect(
        (await asked(unmonitored: false)).query,
        isNot(contains('unmonitored')),
      );
    });

    test('send nothing else new in the request', () async {
      expect((await asked(unmonitored: true)).query.keys.toSet(), {
        'start',
        'end',
        'unmonitored',
      });
    });

    test('keep the unmonitored state of the movie', () async {
      final harness = _harness([
        {..._movie(5), 'monitored': false},
      ]);

      final events = await succeed(
        harness.calendar.events(_from, _to, unmonitored: true),
      );

      expect(events.map((e) => e.state), everyElement(ItemState.unmonitored));
      expect(events, isNotEmpty);
    });
  });

  group('the artwork of a movie', () {
    test('is on each of its events', () async {
      final events = await _events(_harness());

      for (final event in events) {
        final wire = records(_movie(event.itemRef.remoteId)['images']);
        expect(event.images.map((image) => image.type), [
          MediaImageType.poster,
          MediaImageType.fanart,
        ]);
        expect(event.images.map((image) => image.remoteUrl), [
          for (final image in wire) Uri.parse(image['remoteUrl']! as String),
        ]);
      }
      expect(events, isNotEmpty);
    });

    test('is empty for a movie without images', () async {
      final harness = _harness([
        {..._movie(7)}..remove('images'),
      ]);

      final events = await _events(harness);

      expect(events, isNotEmpty);
      expect(events.expand((event) => event.images), isEmpty);
    });
  });

  group('the tags of a movie', () {
    test('are on each of its events', () async {
      final harness = _harness([
        {
          ..._movie(7),
          'tags': [3, 4],
        },
        {..._movie(5), 'tags': <int>[]},
        {..._movie(6)}..remove('tags'),
        {
          ..._movie(2),
          'tags': [9, 'x', null],
        },
      ]);

      final events = await _events(harness);

      Set<int> tagsOf(int id) => {
        for (final event in events)
          if (event.itemRef.remoteId == id) ...?event.tagIds,
      };
      expect(tagsOf(7), {3, 4});
      expect(tagsOf(5), isEmpty);
      expect(tagsOf(6), isEmpty);
      expect(tagsOf(2), {9});
      expect(
        events.where((e) => e.itemRef.remoteId == 7).length,
        greaterThan(1),
      );
    });
  });

  test('has an event for each release date, oldest first', () async {
    final events = await _events(_harness());

    expect(events.map(_summary), unorderedEquals(_recorded));
    final dates = [for (final event in events) event.date];
    expect(dates, [...dates]..sort());
  });

  test('names the movie of each event', () async {
    final events = await _events(_harness());

    for (final event in events) {
      expect(event.itemRef, movieRef(event.itemRef.remoteId));
      expect(event.title, _movie(event.itemRef.remoteId)['title']);
    }
  });

  group('a release date', () {
    test('is local midnight of its day, not an instant in UTC', () async {
      final events = await _events(_harness());

      expect(events, isNotEmpty);
      for (final event in events) {
        expect(event.date.isUtc, isFalse);
        expect(
          event.date,
          DateTime(event.date.year, event.date.month, event.date.day),
        );
      }
    });

    for (final (name, wire, day) in [
      ('a month', '2026-03-01T00:00:00Z', DateTime(2026, 3)),
      ('a year', '2027-01-01T00:00:00Z', DateTime(2027)),
      ('spring', '2026-03-29T00:00:00Z', DateTime(2026, 3, 29)),
      ('autumn', '2026-09-06T00:00:00Z', DateTime(2026, 9, 6)),
    ]) {
      test('keeps its day at the start of $name', () async {
        final harness = _harness([
          _undated({'digitalRelease': wire}),
        ]);

        final events = await _events(harness);

        expect(events.single.date, day);
      });
    }

    test('is in the window of its own local day only', () async {
      Future<List<(int, CalendarDateKind, DateTime)>> on(DateTime day) async {
        final events = await _events(
          _harness(),
          from: day,
          to: DateTime(day.year, day.month, day.day + 1),
        );
        return events.map(_summary).toList();
      }

      expect(await on(DateTime(2021, 9, 14)), isEmpty);
      expect(await on(DateTime(2021, 9, 15)), [
        (1, _cinema, DateTime(2021, 9, 15)),
      ]);
      expect(await on(DateTime(2021, 9, 16)), isEmpty);
    });

    test('is not taken from releaseDate', () async {
      final harness = _harness([
        _undated({'releaseDate': '2021-09-15T00:00:00Z'}),
      ]);

      expect(await _events(harness), isEmpty);
    });

    for (final (name, value) in <(String, Object?)>[
      ('null', null),
      ('empty', ''),
      ('not a date', 'soon'),
      ('not a text', 2021),
    ]) {
      test('is left out when $name', () async {
        final harness = _harness([
          _undated({
            'inCinemas': value,
            'digitalRelease': '2021-10-21T00:00:00Z',
          }),
        ]);

        final events = await _events(harness);

        expect(events.map(_summary), [(1, _digital, DateTime(2021, 10, 21))]);
      });
    }
  });

  group('the state of an event', () {
    Future<Map<int, ItemState>> states(Harness harness) async => {
      for (final event in await _events(harness))
        event.itemRef.remoteId: event.state,
    };

    test('is that of the movie', () async {
      expect(await states(_harness()), {
        1: ItemState.downloaded,
        2: ItemState.missing,
        3: ItemState.missing,
        4: ItemState.downloaded,
        5: ItemState.missing,
        6: ItemState.downloaded,
        7: ItemState.downloaded,
      });
    });

    test('follows what the server says about the movie', () async {
      final harness = _harness([
        {..._movie(2), 'isAvailable': false},
        {..._movie(5), 'monitored': false},
      ]);

      expect(await states(harness), {
        2: ItemState.unreleased,
        5: ItemState.unmonitored,
      });
    });

    test('is downloading for a queued movie', () async {
      for (final id in [1, 5]) {
        final harness = _harness()..enqueue(id);

        final found = await states(harness);

        expect(found[id], ItemState.downloading);
        expect(found[2], ItemState.missing);
      }
    });

    test('is needs attention for a blocked import', () async {
      final harness = _harness()
        ..enqueue(5, {'trackedDownloadState': 'importBlocked'});

      expect((await states(harness))[5], ItemState.needsAttention);
    });
  });

  test('is empty when nothing is coming', () async {
    expect(await _events(_harness([])), isEmpty);
  });

  test('does not need a movie to have any date', () async {
    expect(await _events(_harness([_undated()])), isEmpty);
  });

  test('passes a failure on', () async {
    final harness = _harness()..server.down = failedAnswer(const Unreachable());

    expect(
      await failureOf(harness.calendar.events(_from, _to)),
      isA<Unreachable>(),
    );
    expect(harness.asked('calendar').length, lessThanOrEqualTo(1));
  });

  test('fails when the queue cannot be read', () async {
    final harness = _harness()
      ..server.answers['api/v3/queue'] = failedAnswer(
        const ServerError(statusCode: 500),
        status: 500,
      );

    expect(
      await failureOf(harness.calendar.events(_from, _to)),
      isA<ServerError>(),
    );
  });

  for (final (name, body) in <(String, Object?)>[
    ('an object', <String, Object?>{}),
    ('a list of texts', ['no']),
    ('a movie without an id', [_movie(1)..remove('id')]),
    ('a movie without a title', [_movie(1)..remove('title')]),
  ]) {
    test('cannot understand $name', () async {
      final harness = Harness()..serve('calendar', body);

      expect(
        await failureOf(harness.calendar.events(_from, _to)),
        isA<MalformedResponse>(),
      );
    });
  }
}

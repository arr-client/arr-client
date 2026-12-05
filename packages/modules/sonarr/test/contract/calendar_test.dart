import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'overview_support.dart';
import 'support.dart';

final _from = DateTime.utc(2026);
final _to = DateTime.utc(2100);

Map<String, Object?> _episode(Map<String, Object?> changes, {int id = 82}) => {
  ...byId(records('overview_calendar'), 82),
  'id': id,
  ...changes,
};

FakeOverview _serving(List<Map<String, Object?>> episodes) => FakeOverview()
  ..calendar.clear()
  ..calendar.addAll(episodes);

Future<List<CalendarEvent>> _events(
  FakeOverview server, {
  DateTime? from,
  DateTime? to,
}) => ok(Harness(server: server).calendar.events(from ?? _from, to ?? _to));

DateTime _dayOf(DateTime instant) {
  final local = instant.toLocal();
  return DateTime(local.year, local.month, local.day);
}

DateTime _dayAfter(DateTime day, [int days = 1]) =>
    DateTime(day.year, day.month, day.day + days);

void main() {
  test('asks once, with the series of each episode', () async {
    final server = FakeOverview();

    await _events(server);

    final request = server.asked('calendar').single;
    expect(request.method, HttpMethod.get);
    expect(server.requests.map((r) => r.path).toSet(), {
      'api/v3/calendar',
      'api/v3/queue',
    });
    expect(server.writes, isEmpty);
    expect(request.query['includeSeries'], ['true']);
    expect(request.query['start']!.single, endsWith('Z'));
    expect(request.query['end']!.single, endsWith('Z'));
  });

  test(
    'asks for the files, and for unmonitored episodes only when told',
    () async {
      final server = FakeOverview();

      await _events(server);
      await ok(
        Harness(server: server).calendar.events(_from, _to, unmonitored: true),
      );

      final requests = server.asked('calendar');
      expect(requests.first.query['includeEpisodeFile'], ['true']);
      expect(requests.first.query.containsKey('unmonitored'), isFalse);
      expect(requests.last.query['unmonitored'], ['true']);
      expect(server.writes, isEmpty);
    },
  );

  group('the slot of an episode', () {
    Future<EpisodeSlot> read(
      Map<String, Object?> changes, {
      Map<String, Object?> series = const {},
    }) async {
      final record = _episode(changes);
      record['series'] = {
        ...record['series']! as Map<String, Object?>,
        ...series,
      };
      final events = await ok(
        Harness(server: _serving([record])).calendar
            .events(_from, _to, unmonitored: true),
      );
      return events.single.slot!;
    }

    test('reads the recorded episodes as the server says', () async {
      final events = await _events(FakeOverview());

      final slots = {for (final e in events) e.itemRef.remoteId: e.slot!};
      expect(slots[40]!.hasFile, isTrue);
      expect(slots[40]!.runtime, const Duration(minutes: 24));
      expect(slots[40]!.markers, {CalendarMarker.seasonPremiere});
      expect(slots[47]!.hasFile, isFalse);
      expect(slots[47]!.monitored, isTrue);
      expect(slots[47]!.markers, {CalendarMarker.seriesFinale});
      expect(slots[82]!.runtime, const Duration(minutes: 47));
      expect(slots[82]!.markers, isEmpty);
      expect(slots[82]!.daily, isFalse);
      expect(slots.values.every((slot) => !slot.downloading), isTrue);
    });

    test('a queued episode is downloading', () async {
      final server = _serving([_episode({})])..enqueue(82);

      expect((await _events(server)).single.slot!.downloading, isTrue);
    });

    test('a grabbed episode is downloading', () async {
      expect((await read({'grabbed': true})).downloading, isTrue);
    });

    test('an unmonitored series is unmonitored in each episode', () async {
      expect((await read({}, series: {'monitored': false})).monitored, isFalse);
      expect((await read({'monitored': false})).monitored, isFalse);
      expect((await read({})).monitored, isTrue);
    });

    test('takes the runtime of the series when the episode has none', () async {
      final record = _episode({})..remove('runtime');
      record['series'] = {
        ...record['series']! as Map<String, Object?>,
        'runtime': 31,
      };

      expect(
        (await _events(_serving([record]))).single.slot!.runtime,
        const Duration(minutes: 31),
      );
    });

    test('reads the tags of the series', () async {
      expect(
        (await read(
          {},
          series: {
            'tags': [3, 5],
          },
        )).tagIds,
        {3, 5},
      );
      expect((await read({}, series: {'tags': <int>[]})).tagIds, isEmpty);
    });

    test('a daily series is told', () async {
      expect((await read({}, series: {'seriesType': 'daily'})).daily, isTrue);
    });

    for (final (name, changes, expected) in [
      (
        'the first episode of the first season is the premiere of the series',
        {'seasonNumber': 1, 'episodeNumber': 1},
        {CalendarMarker.seriesPremiere},
      ),
      (
        'the first episode of a later season is a season premiere',
        {'seasonNumber': 3, 'episodeNumber': 1},
        {CalendarMarker.seasonPremiere},
      ),
      (
        'the first special is not a premiere',
        {'seasonNumber': 0, 'episodeNumber': 1},
        {CalendarMarker.special},
      ),
      (
        'episode zero is a special',
        {'seasonNumber': 2, 'episodeNumber': 0},
        {CalendarMarker.special},
      ),
      (
        'a midseason finale',
        {'finaleType': 'midseason'},
        {CalendarMarker.midseasonFinale},
      ),
      (
        'a season finale',
        {'finaleType': 'season'},
        {CalendarMarker.seasonFinale},
      ),
      (
        'a series finale',
        {'finaleType': 'series'},
        {CalendarMarker.seriesFinale},
      ),
      (
        'a finale of a kind it does not know',
        {'finaleType': 'someday'},
        <CalendarMarker>{},
      ),
      (
        'a file below the cutoff',
        {
          'hasFile': true,
          'episodeFile': {'qualityCutoffNotMet': true},
        },
        {CalendarMarker.cutoffNotMet},
      ),
      (
        'a file that meets the cutoff',
        {
          'hasFile': true,
          'episodeFile': {'qualityCutoffNotMet': false},
        },
        <CalendarMarker>{},
      ),
      (
        'scene numbering that is not verified',
        {'unverifiedSceneNumbering': true},
        {CalendarMarker.sceneNumberingNotVerified},
      ),
      (
        'a premiere that is also a finale',
        {'seasonNumber': 2, 'episodeNumber': 1, 'finaleType': 'season'},
        {CalendarMarker.seasonPremiere, CalendarMarker.seasonFinale},
      ),
    ]) {
      test('marks $name', () async {
        expect((await read(changes)).markers, expected);
      });
    }

    test('marks an anime episode without an absolute number', () async {
      final slot = await read(
        {'unverifiedSceneNumbering': true}..remove('absoluteEpisodeNumber'),
        series: {'seriesType': 'anime'},
      );

      expect(slot.markers, {CalendarMarker.missingAbsoluteNumber});
    });

    test('an anime episode with its number is not marked', () async {
      final slot = await read(
        {'absoluteEpisodeNumber': 12},
        series: {'seriesType': 'anime'},
      );

      expect(slot.markers, isEmpty);
    });

    test('an anime special needs no absolute number', () async {
      final slot = await read(
        {'seasonNumber': 0, 'episodeNumber': 4}
          ..remove('absoluteEpisodeNumber'),
        series: {'seriesType': 'anime'},
      );

      expect(slot.markers, {CalendarMarker.special});
    });
  });

  test('unmonitored episodes come only when asked for', () async {
    final server = _serving([
      _episode({}),
      _episode({'monitored': false}, id: 81),
    ]);

    final monitored = await _events(server);
    final every = await ok(
      Harness(server: server).calendar.events(_from, _to, unmonitored: true),
    );

    expect(monitored.map((event) => event.itemRef), [episodeRef(82)]);
    expect(
      every.map((event) => event.itemRef.remoteId),
      unorderedEquals([81, 82]),
    );
    expect(
      every
          .singleWhere((event) => event.itemRef.remoteId == 81)
          .status(DateTime.utc(2100)),
      CalendarStatus.unmonitored,
    );
  });

  test('each episode is an event, a season released at once too', () async {
    final events = await _events(FakeOverview());

    expect(
      events.map((event) => event.itemRef),
      unorderedEquals([
        for (final id in [40, 41, 42, 43, 44, 45, 46, 47, 81, 82])
          episodeRef(id),
      ]),
    );
    expect(events.map((event) => event.dateKind).toSet(), {
      CalendarDateKind.airDate,
    });
    expect(events.map((event) => event.date), [
      for (var i = 0; i < 8; i++) DateTime.utc(2026, 6, 25, 4),
      DateTime.utc(2026, 9, 16, 4),
      DateTime.utc(2026, 9, 23, 4),
    ]);
    expect(events.every((event) => event.date.isUtc), isTrue);
  });

  test('an event names its series, number and episode', () async {
    final record = _episode({});
    rename(record, 'Slow Horses', 'Signals');

    final events = await _events(_serving([record]));

    expect(events.single.title, titled('Slow Horses', 'S06E02', 'Signals'));
    expect(events.single.groupTitle, 'Slow Horses');
  });

  for (final (season, episode, number) in [
    (0, 3, 'S00E03'),
    (1, 100, 'S01E100'),
    (2026, 5, 'S2026E05'),
  ]) {
    test('numbers an episode $number', () async {
      final record = _episode({
        'seasonNumber': season,
        'episodeNumber': episode,
      });
      rename(record, 'Slow Horses', 'Signals');

      final events = await _events(_serving([record]));

      expect(events.single.title, titled('Slow Horses', number, 'Signals'));
    });
  }

  group('by the type of the series', () {
    Future<String> titleOf(
      String type, {
      int? absolute,
      String? airDate = '2026-09-23',
    }) async {
      final record = _episode({
        'absoluteEpisodeNumber': ?absolute,
        'airDate': airDate,
      });
      rename(record, 'Cowboy Bebop', 'Asteroid Blues');
      record['series'] = {
        ...record['series']! as Map<String, Object?>,
        'seriesType': type,
      };
      return (await _events(_serving([record]))).single.title;
    }

    test('an anime episode has its absolute number after the number', () async {
      expect(
        await titleOf('anime', absolute: 105),
        'Cowboy Bebop - S06E02 (#105) - Asteroid Blues',
      );
    });

    test('an anime episode without one is as any other', () async {
      expect(await titleOf('anime'), 'Cowboy Bebop - S06E02 - Asteroid Blues');
    });

    test('a daily episode is named by the day it aired', () async {
      expect(
        await titleOf('daily', airDate: '2026-12-01'),
        'Cowboy Bebop - 2026-12-01 - Asteroid Blues',
      );
    });

    test('a daily episode without a day is as any other', () async {
      expect(
        await titleOf('daily', airDate: null),
        'Cowboy Bebop - S06E02 - Asteroid Blues',
      );
    });

    for (final type in ['standard', 'somethingNew']) {
      test('a $type series is named by season and episode', () async {
        expect(
          await titleOf(type, absolute: 105),
          'Cowboy Bebop - S06E02 - Asteroid Blues',
        );
      });
    }
  });

  test('episodes of one season at one time are told apart', () async {
    final events = await _events(FakeOverview());

    expect(events.map((event) => event.title).toSet(), hasLength(10));
  });

  test('names an episode whose series the record lacks', () async {
    final record = _episode({'title': 'Signals'})..remove('series');

    final events = await _events(_serving([record]));

    expect(events.single.title, contains('S06E02'));
    expect(events.single.groupTitle, isNull);
    expect(events.single.title, contains('Signals'));
    expect(events.single.title, isNot(contains('null')));
  });

  test('names an episode without a title of its own', () async {
    final record = _episode({})..remove('title');
    record['series'] = {'title': 'Slow Horses'};

    final events = await _events(_serving([record]));

    expect(events.single.title, startsWith('Slow Horses'));
    expect(events.single.title, contains('S06E02'));
    expect(events.single.title, isNot(contains('null')));
  });

  group("in the device's time zone", () {
    for (final time in ['00:00', '04:00', '11:30', '18:15', '23:59']) {
      test('an episode at $time UTC is on its local day', () async {
        final aired = DateTime.parse('2026-09-16T$time:00Z');
        final server = _serving([
          _episode({
            'airDate': '2026-01-01',
            'airDateUtc': aired.toIso8601String(),
          }),
        ]);
        final day = _dayOf(aired);

        final on = await _events(server, from: day, to: _dayAfter(day));
        final before = await _events(server, from: _dayAfter(day, -1), to: day);
        final after = await _events(
          server,
          from: _dayAfter(day),
          to: _dayAfter(day, 2),
        );

        expect(on.single.date, aired);
        expect(before, isEmpty);
        expect(after, isEmpty);
      });
    }

    for (final day in [
      DateTime(2026, 3, 8),
      DateTime(2026, 3, 29),
      DateTime(2026, 4, 5),
      DateTime(2026, 9, 6),
      DateTime(2026, 9, 27),
      DateTime(2026, 10, 25),
      DateTime(2026, 11, 1),
      DateTime(2026, 12, 31),
    ]) {
      final name = '${day.year}-${day.month}-${day.day}';
      test('the day $name holds its midnights', () async {
        final next = _dayAfter(day);
        const second = Duration(seconds: 1);
        final server = _serving([
          for (final (id, aired) in [
            (1, day.subtract(second)),
            (2, day),
            (3, next.subtract(second)),
            (4, next),
          ])
            _episode({'airDateUtc': aired.toUtc().toIso8601String()}, id: id),
        ]);

        final events = await _events(server, from: day, to: next);

        expect(events.map((event) => event.itemRef), [
          episodeRef(2),
          episodeRef(3),
        ]);
      });
    }
  });

  test('an episode without a time is not an event', () async {
    final record = _episode({})..remove('airDateUtc');

    expect(await _events(_serving([record])), isEmpty);
  });

  for (final (name, changes, state) in [
    ('with its file', {'hasFile': true}, ItemState.downloaded),
    ('aired without a file', {'hasFile': false}, ItemState.missing),
    (
      'still to air',
      {'hasFile': false, 'airDateUtc': '2099-01-01T00:00:00Z'},
      ItemState.unreleased,
    ),
  ]) {
    test('an episode $name is ${state.name}', () async {
      final events = await _events(_serving([_episode(changes)]));

      expect(events.single.state, state);
    });
  }

  for (final hasFile in [true, false]) {
    final name = hasFile ? 'with' : 'without';
    test('a queued episode $name a file is downloading', () async {
      final server = _serving([
        _episode({'hasFile': hasFile}),
        _episode({'hasFile': hasFile}, id: 81),
      ])..enqueue(82);

      final events = await _events(server);

      expect(events.map((event) => (event.itemRef, event.state)), [
        (episodeRef(82), ItemState.downloading),
        (episodeRef(81), hasFile ? ItemState.downloaded : ItemState.missing),
      ]);
    });
  }

  for (final path in ['queue', 'calendar']) {
    test('fails when the $path cannot be read', () async {
      final server = FakeOverview()..breaks(path);

      expect(
        await failureOf(Harness(server: server).calendar.events(_from, _to)),
        isA<ServerError>(),
      );
      expect(server.asked(path), hasLength(1));
    });
  }

  test('a queue that is not found is a server error', () async {
    final server = FakeOverview()..breaks('queue', status: 404);

    expect(
      await failureOf(Harness(server: server).calendar.events(_from, _to)),
      isA<ServerError>(),
    );
  });

  for (final field in ['id', 'seasonNumber', 'episodeNumber']) {
    test('cannot understand an episode without $field', () async {
      final record = _episode({})..remove(field);
      final harness = Harness(server: _serving([record]));

      expect(
        await failureOf(harness.calendar.events(_from, _to)),
        isA<MalformedResponse>(),
      );
    });
  }

  test('passes a failure on, asking once', () async {
    final server = FakeOverview()..goOffline();

    expect(
      await failureOf(Harness(server: server).calendar.events(_from, _to)),
      isA<Unreachable>(),
    );
    expect(server.requests, hasLength(1));
  });
}

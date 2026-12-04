// What the overall history is asked for to name the episode of each event, as
// the Activity screen lists it. The records are those recorded from Sonarr
// 4.0.20.3014 (overview_history_since) and embed `episode` and `series` only
// when asked for, as the servers do. The background check keeps its lean read.

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'overview_support.dart';
import 'support.dart';

Future<List<HistoryEvent>> _events(
  FakeOverview server, {
  bool withEpisodes = true,
}) async => (await ok(
  Harness(server: server).history.history(withEpisodes: withEpisodes),
)).items;

void main() {
  test('is asked for with the episode and series, once', () async {
    final server = FakeOverview();

    await _events(server);

    final asked = server.asked('history');
    expect(asked, hasLength(1));
    expect(asked.single.query['includeEpisode'], ['true']);
    expect(asked.single.query['includeSeries'], ['true']);
  });

  test('gives each event the season and episode it embeds', () async {
    final events = await _events(FakeOverview());

    expect(events, isNotEmpty);
    expect(events.map((event) => event.episode), everyElement(isNotNull));
    final recorded = records('overview_history_since');
    for (final event in events) {
      final episode = byId(recorded, event.id)['episode']! as Map;
      expect(event.episode!.seasonNumber, episode['seasonNumber']);
      expect(event.episode!.episodeNumber, episode['episodeNumber']);
      expect(event.episode!.seriesType, SeriesType.standard);
    }
  });

  test(
    'names the absolute number of an anime and the day of a daily',
    () async {
      final server = FakeOverview();
      final first = server.imports[0];
      first['series'] = {...first['series']! as Map, 'seriesType': 'anime'};
      first['episode'] = {
        ...first['episode']! as Map,
        'absoluteEpisodeNumber': 105,
      };
      final second = server.imports[1];
      second['series'] = {...second['series']! as Map, 'seriesType': 'daily'};

      final events = {for (final e in await _events(server)) e.id: e};

      final anime = events[first['id']]!.episode!;
      expect(anime.seriesType, SeriesType.anime);
      expect(anime.absoluteEpisodeNumber, 105);
      final daily = events[second['id']]!.episode!;
      expect(daily.seriesType, SeriesType.daily);
      expect(daily.airDay, isNotNull);
    },
  );

  test('leaves the episode out where the server embeds none', () async {
    final server = FakeOverview();
    for (final record in server.imports) {
      record.remove('episode');
    }

    final events = await _events(server);

    expect(events, isNotEmpty);
    expect(events.map((event) => event.episode), everyElement(isNull));
  });

  test('is not asked for unless wanted, as by a background check', () async {
    final server = FakeOverview();

    final events = await _events(server, withEpisodes: false);

    final asked = server.asked('history').single;
    expect(asked.query.containsKey('includeEpisode'), isFalse);
    expect(asked.query.containsKey('includeSeries'), isFalse);
    expect(events.map((event) => event.episode), everyElement(isNull));
  });
}

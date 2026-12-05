import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sonarr/src/models/series_record.dart';
import 'package:sonarr/src/screens/series_facts.dart';

const _versions = ['4.0.0.748', '4.0.20.3014', '5.0.0.3041'];

List<Map<String, Object?>> _series(String version) => (jsonDecode(
  File('test/fixtures/$version/series.json').readAsStringSync(),
) as List<Object?>).cast<Map<String, Object?>>();

Series _read(Map<String, Object?> record) => readSeries(
  record,
  ItemRef(
    instanceId: 'i1',
    kind: MediaKind.series,
    remoteId: record['id']! as int,
  ),
  ItemState.downloaded,
);

DateTime? _utc(Object? value) =>
    value is String ? DateTime.parse(value).toUtc() : null;

void main() {
  for (final version in _versions) {
    group('Sonarr $version', () {
      test('every series keeps the facts of the header', () {
        for (final record in _series(version)) {
          final series = _read(record);
          final statistics = record['statistics']! as Map<String, Object?>;

          expect(series.ids.tvdb, record['tvdbId']);
          expect(series.ids.tmdb, record['tmdbId']);
          expect(series.ids.tvMaze, record['tvMazeId']);
          expect(series.ids.imdb, record['imdbId']);
          expect(series.firstAired, _utc(record['firstAired']));
          expect(series.lastAired, _utc(record['lastAired']));
          expect(series.previousAiring, _utc(record['previousAiring']));
          expect(series.nextAiring, _utc(record['nextAiring']));
          expect(
            series.originalLanguage,
            (record['originalLanguage']! as Map<String, Object?>)['name'],
          );
          expect(series.episodeFileCount, statistics['episodeFileCount']);
          expect(series.alternateTitles.map((title) => title.title), [
            for (final entry in record['alternateTitles']! as List<Object?>)
              (entry! as Map<String, Object?>)['title'],
          ]);
        }
      });

      test('the links of every series are https with numeric ids', () {
        for (final record in _series(version)) {
          final links = seriesLinks(_read(record).ids);

          expect(links, isNotEmpty);
          for (final link in links) {
            expect(link.url.scheme, 'https');
            expect(link.url.hasAuthority, isTrue);
            expect(link.url.userInfo, isEmpty);
            expect(link.url.toString(), isNot(contains('apikey')));
          }
          expect(
            links.any((link) => link.site == SeriesLinkSite.tmdb),
            record.containsKey('tmdbId'),
          );
        }
      });

      test('a series missing every optional field still reads', () {
        final bare = {
          'id': 9,
          'title': 'Bare',
          'status': 'continuing',
          'monitored': true,
        };

        final series = _read(bare);

        expect(series.ids.tvdb, isNull);
        expect(series.firstAired, isNull);
        expect(series.originalLanguage, isNull);
        expect(series.alternateTitles, isEmpty);
        expect(seriesLinks(series.ids), isEmpty);
        expect(runningYears(series), isNull);
      });
    });
  }

  test('4.0.0.748 has no TMDB id and 4.0.20.3014 does', () {
    expect(_series('4.0.0.748').every((r) => !r.containsKey('tmdbId')), true);
    expect(_series('4.0.20.3014').any((r) => r.containsKey('tmdbId')), true);
  });

  test('the alternate titles carry their season and scene source', () {
    final series = _read({
      'id': 9,
      'title': 'Titled',
      'alternateTitles': [
        {'title': 'All', 'seasonNumber': -1},
        {
          'title': 'Some',
          'seasonNumber': 2,
          'sceneSeasonNumber': 3,
          'sceneOrigin': 'tvdb',
        },
        {'title': '', 'seasonNumber': 1},
        'not an object',
      ],
    });

    expect(series.alternateTitles, hasLength(2));
    expect(series.alternateTitles[0].seasonNumber, isNull);
    expect(series.alternateTitles[1].seasonNumber, 2);
    expect(series.alternateTitles[1].sceneSeasonNumber, 3);
    expect(series.alternateTitles[1].sceneOrigin, 'tvdb');
  });

  test('an IMDb id that is not tt and digits is dropped', () {
    for (final id in ['tt1/../x', 'tt0055662?k=1', 'x', '', 12, null]) {
      expect(SeriesIds.imdbOf(id), isNull);
    }
    expect(SeriesIds.imdbOf('tt0055662'), 'tt0055662');
  });

  test('the six links are built from fixed hosts and the ids', () {
    final links = seriesLinks(
      const SeriesIds(tvdb: 71471, tmdb: 1930, tvMaze: 2139, imdb: 'tt0055662'),
    );

    expect(
      {for (final link in links) link.site: '${link.url}'},
      {
        SeriesLinkSite.tvdb: 'https://thetvdb.com/?tab=series&id=71471',
        SeriesLinkSite.imdb: 'https://www.imdb.com/title/tt0055662/',
        SeriesLinkSite.tmdb: 'https://www.themoviedb.org/tv/1930',
        SeriesLinkSite.tvMaze: 'https://www.tvmaze.com/shows/2139',
        SeriesLinkSite.trakt: 'https://trakt.tv/search/tvdb/71471?id_type=show',
        SeriesLinkSite.mdbList: 'https://mdblist.com/?tvdbid=71471',
      },
    );
  });

  group('running years', () {
    Series series(
      SeriesStatus status, {
      int? year,
      DateTime? firstAired,
      DateTime? lastAired,
    }) => Series(
      ref: const ItemRef(instanceId: 'i1', kind: MediaKind.series, remoteId: 1),
      title: 'T',
      sortTitle: 't',
      monitored: true,
      state: ItemState.downloaded,
      status: status,
      year: year,
      firstAired: firstAired,
      lastAired: lastAired,
    );

    test('an ended series runs from its year to its last aired year', () {
      expect(
        runningYears(
          series(SeriesStatus.ended, year: 2008, lastAired: DateTime.utc(2013)),
        ),
        (start: 2008, end: 2013, open: false),
      );
    });

    test('a continuing series has an open end', () {
      expect(
        runningYears(
          series(
            SeriesStatus.continuing,
            year: 2019,
            lastAired: DateTime.utc(2024),
          ),
        ),
        (start: 2019, end: null, open: true),
      );
    });

    test('an ended series of one year shows that year only', () {
      expect(
        runningYears(
          series(SeriesStatus.ended, year: 2008, lastAired: DateTime.utc(2008)),
        ),
        (start: 2008, end: null, open: false),
      );
      expect(runningYears(series(SeriesStatus.ended, year: 2008)), (
        start: 2008,
        end: null,
        open: false,
      ));
    });

    test('the first aired year stands in for a missing year', () {
      expect(
        runningYears(
          series(SeriesStatus.upcoming, firstAired: DateTime.utc(2027)),
        ),
        (start: 2027, end: null, open: true),
      );
      expect(runningYears(series(SeriesStatus.unknown)), isNull);
    });
  });

  group('relative date', () {
    final now = DateTime(2026, 12, 5, 15);

    ({RelativeUnit unit, int count, bool future}) of(DateTime date) =>
        relativeDate(date, now);

    test('today, tomorrow and yesterday go by calendar day', () {
      expect(of(DateTime(2026, 12, 5, 23, 59)).unit, RelativeUnit.today);
      expect(of(DateTime(2026, 12, 6, 0, 1)).unit, RelativeUnit.tomorrow);
      expect(of(DateTime(2026, 12, 4, 23, 59)).unit, RelativeUnit.yesterday);
    });

    test('days, months and years', () {
      expect(of(DateTime(2026, 12, 9)), (
        unit: RelativeUnit.days,
        count: 4,
        future: true,
      ));
      expect(of(DateTime(2026, 11, 25)), (
        unit: RelativeUnit.days,
        count: 10,
        future: false,
      ));
      expect(of(DateTime(2027, 3, 5)).unit, RelativeUnit.months);
      expect(of(DateTime(2021, 12, 5)), (
        unit: RelativeUnit.years,
        count: 5,
        future: false,
      ));
    });
  });
}

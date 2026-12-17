import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prowlarr/src/models/app_names.dart';
import 'package:prowlarr/src/models/history_records.dart';
import 'package:prowlarr/src/models/indexer_records.dart';

import 'support.dart';

const _all = IndexerHistoryFilter();
final _from = DateTime.utc(2026, 11, 9);
final _to = DateTime.utc(2026, 12, 10);

IndexerStatistics _statistics(Harness harness) =>
    harness.indexers as IndexerStatistics;

Map<String, Object?> _row(Map<String, Object?> data, {int id = 1}) => {
  'id': id,
  'indexerId': 1,
  'date': '2026-12-09T11:00:37Z',
  'successful': true,
  'eventType': 'indexerQuery',
  'data': data,
};

Map<String, Object?> _page(List<Map<String, Object?>> rows) => {
  'page': 1,
  'pageSize': 50,
  'totalRecords': rows.length,
  'records': rows,
};

Future<IndexerEvent> _read(Map<String, Object?> data) async {
  final harness = Harness();
  harness.server.routes['GET history'] = jsonAnswer(_page([_row(data)]));
  return (await succeed(harness.history.page(_all))).items.single;
}

List<File> _recorded(String name) => [
  for (final version in Directory('test/fixtures').listSync())
    if (version is Directory && File('${version.path}/$name.json').existsSync())
      File('${version.path}/$name.json'),
];

void main() {
  group('the app, the kind of search and the time of a history event', () {
    test('every recorded version of the history carries the fields', () {
      final files = _recorded('history');
      expect(files, isNotEmpty);
      for (final file in files) {
        final wire = records(
          (jsonDecode(file.readAsStringSync()) as Map)['records'],
        );
        final page = historyPage(jsonDecode(file.readAsStringSync()), page: 1);
        expect(page.items, hasLength(wire.length), reason: file.path);
        for (final (index, event) in page.items.indexed) {
          final data = wire[index]['data']! as Map<String, Object?>;
          expect(event.app, data['source'], reason: file.path);
          expect(event.queryType, data['queryType'], reason: file.path);
          expect(
            event.elapsedMs,
            data['elapsedTime'] == null
                ? isNull
                : int.parse('${data['elapsedTime']}'),
            reason: file.path,
          );
        }
      }
    });

    test(
      'a query of the recorded history says who asked and how long',
      () async {
        final harness = Harness();
        final page = await succeed(harness.history.page(_all));

        final query = page.items.first;
        expect(query.app, 'Prowlarr');
        expect(query.queryType, 'search');
        expect(query.elapsedMs, 0);
        expect(page.items[2].app, 'Other');
        expect(page.items[2].queryType, isNull);
        expect(page.items[2].elapsedMs, isNull);
      },
    );

    test(
      'an edited copy with a version-bearing agent drops the version',
      () async {
        final event = await _read({
          'source': 'Sonarr/4.0.9.2244 (ubuntu 22.04)',
          'queryType': 'tv-search',
          'elapsedTime': '12000',
        });

        expect(event.app, 'Sonarr');
        expect(event.queryType, 'tv');
        expect(event.elapsedMs, 12000);
      },
    );

    test(
      'a known app is named from the list, anything else is no app',
      () async {
        expect((await _read({'source': '  radarr/5.0  '})).app, 'Radarr');
        expect((await _read({'source': 'qbittorrent'})).app, 'qBittorrent');
        expect((await _read({'source': 'Other'})).app, 'Other');
        for (final odd in [
          'My own script',
          'x' * 500,
          '\u{1F3AC}' * 100,
          'Sonarr (apikey=abcdef)',
          'me@example.com',
          'example.com',
          'michael',
        ]) {
          expect((await _read({'source': odd})).app, isNull, reason: odd);
        }
      },
    );

    test(
      'a field that is missing or not a number is left out, not zero',
      () async {
        final bare = await _read({});
        expect(bare.app, isNull);
        expect(bare.queryType, isNull);
        expect(bare.elapsedMs, isNull);
        for (final bad in <Object?>[
          null,
          '',
          ' ',
          'fast',
          '1.5',
          '-3',
          -3,
          1.5,
          true,
          [],
          {},
        ]) {
          expect(
            (await _read({'elapsedTime': bad, 'source': bad, 'queryType': bad}))
                .elapsedMs,
            isNull,
            reason: '$bad',
          );
        }
        final blank = await _read({'source': '   ', 'queryType': ''});
        expect(blank.app, isNull);
        expect(blank.queryType, isNull);
      },
    );

    test('reads a time sent as a number or as text', () async {
      expect((await _read({'elapsedTime': 2000})).elapsedMs, 2000);
      expect((await _read({'elapsedTime': '2000'})).elapsedMs, 2000);
      expect((await _read({'elapsedTime': ' 7 '})).elapsedMs, 7);
      expect((await _read({'elapsedTime': '0'})).elapsedMs, 0);
    });

    test('slow starts at the threshold of the indexer figures', () async {
      expect((await _read({'elapsedTime': '1999'})).slow, isFalse);
      expect((await _read({'elapsedTime': '2000'})).slow, isTrue);
      expect((await _read({})).slow, isFalse);
    });
  });

  group('the apps of the statistics', () {
    test('every recorded version of the statistics carries user agents', () {
      final files = _recorded('indexerstats');
      expect(files, isNotEmpty);
      for (final file in files) {
        final wire =
            jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
        final report = indexerReportRecords(wire);
        final agents = records(wire['userAgents']);
        expect(report.apps, hasLength(agents.length), reason: file.path);
        for (final (index, app) in report.apps.indexed) {
          expect(
            app.app,
            indexerAppName(agents[index]['userAgent'] as String?),
            reason: file.path,
          );
          expect(app.queries, agents[index]['numberOfQueries']);
          expect(app.grabs, agents[index]['numberOfGrabs']);
        }
        expect(report.indexers, hasLength(records(wire['indexers']).length));
      }
    });

    test('reads the apps with the indexers in one request', () async {
      final harness = Harness();
      harness.server.routes['GET indexerstats'] = jsonAnswer(
        fixture('indexerstats'),
      );

      final report = await succeed(
        _statistics(harness).indexerReport(from: _from, to: _to),
      );

      expect(harness.server.sent, ['GET indexerstats']);
      expect(report.indexers, hasLength(3));
      expect(report.apps.single.queries, 14);
      expect(report.apps.single.grabs, 0);
    });

    test('the indexer list is the same as before', () async {
      final harness = Harness();
      harness.server.routes['GET indexerstats'] = jsonAnswer(
        fixture('indexerstats'),
      );

      final stats = await succeed(
        _statistics(harness).indexerStatistics(from: _from, to: _to),
      );

      expect(stats, hasLength(3));
      expect(harness.server.sent, ['GET indexerstats']);
    });

    test(
      'an edited copy with versions keeps the agent names, not the hosts',
      () {
        final report = indexerReportRecords({
          'indexers': <Object?>[],
          'userAgents': [
            {
              'userAgent': 'Sonarr/4.0.1 (linux)',
              'numberOfQueries': 7,
              'numberOfGrabs': 2,
            },
            {
              'userAgent': 'Sonarr/3.0.9',
              'numberOfQueries': 1,
              'numberOfGrabs': 0,
            },
          ],
          'hosts': [
            {
              'host': 'secret-host.invalid',
              'numberOfQueries': 8,
              'numberOfGrabs': 2,
            },
          ],
        });

        expect([for (final app in report.apps) app.app], ['Sonarr', 'Sonarr']);
        expect(
          '${report.apps.map((a) => a.app)}',
          isNot(contains('secret-host')),
        );
      },
    );

    test('a missing, null or broken list of agents leaves no apps', () {
      for (final agents in <Object?>[null, 'x', 5, <Object?>[], {}]) {
        expect(
          indexerReportRecords({'indexers': <Object?>[], 'userAgents': agents})
              .apps,
          isEmpty,
          reason: '$agents',
        );
      }
      expect(indexerReportRecords({'indexers': <Object?>[]}).apps, isEmpty);
    });

    test(
      'an agent without a number, with zeros or with no name is tolerated',
      () {
        final report = indexerReportRecords({
          'indexers': <Object?>[],
          'userAgents': [
            'text',
            {'userAgent': 'None', 'numberOfQueries': 0, 'numberOfGrabs': 0},
            {'userAgent': 'Bad', 'numberOfQueries': 'many'},
            {
              'userAgent': 'Lidarr/1',
              'numberOfQueries': 2.4,
              'numberOfGrabs': -1,
            },
            {'numberOfQueries': 3},
            {'userAgent': '', 'numberOfGrabs': 1},
          ],
        });

        expect(
          [for (final app in report.apps) (app.app, app.queries, app.grabs)],
          [('Lidarr', 2, 0), (null, 3, 0), (null, 0, 1)],
        );
      },
    );
  });

  group('the agent name', () {
    test('is the product token without its version', () {
      expect(indexerAppName('Sonarr/4.0.0'), 'Sonarr');
      expect(indexerAppName('Radarr/5.1.3.8246 (alpine)'), 'Radarr');
      expect(indexerAppName('Prowlarr'), 'Prowlarr');
      expect(indexerAppName('Lidarr/1'), 'Lidarr');
    });

    test('names a known app from the list and nothing else', () {
      expect(indexerAppName('  A \n B\t'), isNull);
      expect(indexerAppName(''), isNull);
      expect(indexerAppName('   '), isNull);
      expect(indexerAppName(null), isNull);
      expect(indexerAppName('/'), isNull);
      expect(indexerAppName('Sonarr/'), 'Sonarr');
      expect(indexerAppName('SONARR/4.0.9 (x)'), 'Sonarr');
      expect(indexerAppName('radarr'), 'Radarr');
      expect(indexerAppName('Mozilla/5.0'), 'Mozilla');
      expect(indexerAppName('Sonarr 4'), isNull);
      expect(indexerAppName('Sonarrr'), isNull);
      expect(indexerAppName('example.com/Sonarr'), isNull);
      for (final name in knownAppNames) {
        expect(indexerAppName(name), name);
        expect(indexerAppName('${name.toUpperCase()}/1.0'), name);
      }
    });
  });
}

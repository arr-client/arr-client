import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'activity_support.dart';
import 'support.dart';
import 'versions_test.dart' show VersionServer;

typedef _Source = ({
  String version,
  Harness Function() harness,
  List<Map<String, Object?>> Function() series,
  List<Map<String, Object?>> Function() events,
});

int? _size(Object? raw) => switch (int.tryParse('${raw ?? ''}')) {
  final size? when size > 0 => size,
  _ => null,
};

Map<String, Object?> _statistics(Map<String, Object?> record) =>
    record['statistics']! as Map<String, Object?>;

void main() {
  final sources = <_Source>[
    for (final version in ['4.0.0.748', '5.0.0.3041'])
      (
        version: version,
        harness: () => Harness(server: VersionServer(version)),
        series: () => VersionServer(version).list('series'),
        events: () => VersionServer(version).list('history_since'),
      ),
    (
      version: '4.0.20.3014',
      harness: ActivityHarness.new,
      series: () => records('series'),
      events: () => records('activity_history_since'),
    ),
  ];

  for (final source in sources) {
    group('Sonarr ${source.version}', () {
      test('the library gives what the statistics group by', () async {
        final raw = source.series();

        final items = (await ok(source.harness().library.list()))
            .cast<Series>();

        expect(items, hasLength(raw.length));
        for (final item in items) {
          final record = raw.singleWhere((r) => r['id'] == item.ref.remoteId);
          final statistics = _statistics(record);
          expect(item.network, record['network']);
          expect(item.genres, record['genres'] ?? isEmpty);
          expect(item.tagIds, {
            ...(record['tags']! as List<Object?>).cast<int>(),
          });
          expect(item.qualityProfileId, record['qualityProfileId']);
          expect(item.sizeOnDisk, statistics['sizeOnDisk'] ?? 0);
          expect(item.episodeFileCount, statistics['episodeFileCount'] ?? 0);
          expect(item.status.name, record['status']);
          expect(item.seriesType.name, record['seriesType']);
          final seasons = record['seasons']! as List<Object?>;
          expect(item.seasons, hasLength(seasons.length));
          for (final (index, season) in item.seasons.indexed) {
            final seasonRecord = seasons[index]! as Map<String, Object?>;
            final seasonStatistics = _statistics(seasonRecord);
            expect(season.number, seasonRecord['seasonNumber']);
            expect(season.episodeCount, seasonStatistics['episodeCount'] ?? 0);
            expect(
              season.episodeFileCount,
              seasonStatistics['episodeFileCount'] ?? 0,
            );
            expect(
              season.totalEpisodeCount,
              seasonStatistics['totalEpisodeCount'] ?? 0,
            );
          }
        }
      });

      test('the library reads series and queue only', () async {
        final harness = source.harness();

        await ok(harness.library.list());

        expect({
          for (final r in harness.server.requests) r.path,
        }, everyElement(anyOf('api/v3/series', 'api/v3/queue')));
      });

      test(
        'an import event gives the size of its file when it has one',
        () async {
          final raw = source.events();

          final events = await ok(
            source.harness().history.importsSince(DateTime.utc(2026)),
          );

          expect(events, hasLength(raw.length));
          var sized = 0;
          for (final event in events) {
            final record = raw.singleWhere((r) => r['id'] == event.id);
            final data = (record['data'] as Map<String, Object?>?) ?? const {};
            expect(
              event.fileSize,
              _size(data['size']),
              reason: 'event ${event.id}',
            );
            if (event.eventType == HistoryEventType.imported &&
                event.fileSize != null) {
              sized++;
            }
          }
          expect(
            sized,
            raw
                .where((r) => r['eventType'] == 'downloadFolderImported')
                .where(
                  (r) =>
                      _size(
                        ((r['data'] as Map<String, Object?>?) ??
                            const {})['size'],
                      ) !=
                      null,
                )
                .length,
          );
        },
      );

      test('asks for the imports of the window in one read, with the import filter', () async {
        final harness = source.harness();

        await ok(harness.history.importsSince(DateTime.utc(2026, 9)));

        final asked = harness.server.requests.single;
        expect(asked.path, 'api/v3/history/since');
        expect(asked.query.keys, ['date', 'eventType']);
        expect(asked.query['eventType'], ['3']);
        expect(
          DateTime.parse(asked.query['date']!.single),
          DateTime.utc(2026, 9),
        );
      });
    });
  }
}

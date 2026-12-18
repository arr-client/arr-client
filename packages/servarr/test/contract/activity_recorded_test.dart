import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Future<List<QueueItem>> _queue(Service service, String fixture) => value(
  service.client(FakeServer.paths({'queue': service.fixture(fixture)})).queue(),
);

Map<String, Object?> _record(
  Service service,
  String fixture,
  bool Function(Map<String, Object?> record) test,
) => service.records(fixture).firstWhere(test);

Future<QueueItem> _item(
  Service service,
  String fixture,
  bool Function(Map<String, Object?> record) test,
) async {
  final id = _record(service, fixture, test)['id'];
  return (await _queue(service, fixture)).singleWhere((item) => item.id == id);
}

Future<QueueItem> _changed(
  Service service,
  String fixture,
  Map<String, Object?> record,
) async {
  final body = {
    ...service.object(fixture),
    'records': [record],
  };
  return (await value(
    service.client(FakeServer.paths({'queue': body})).queue(),
  )).single;
}

void main() {
  for (final service in services) {
    group('${service.name} recorded queue states', () {
      test('paused', () async {
        final item = await _item(
          service,
          'queue_states',
          (record) => record['status'] == 'paused',
        );

        expect(item.status, QueueStatus.paused);
        expect(item.severity, QueueSeverity.ok);
      });

      test('queued', () async {
        final item = await _item(
          service,
          'queue_activity',
          (record) => record['status'] == 'queued',
        );

        expect(item.status, QueueStatus.queued);
        expect(item.eta, isNull);
      });

      test('a warning with only the download client error', () async {
        bool test(Map<String, Object?> record) => record['status'] == 'warning';
        final record = _record(service, 'queue_states', test);

        final item = await _item(service, 'queue_states', test);

        expect(item.status, QueueStatus.warning);
        expect(item.severity, QueueSeverity.ok);
        expect(item.messages, [record['errorMessage']]);
      });

      test(
        'the stalled download needs attention and no healthy one does',
        () async {
          final stalled = await _item(
            service,
            'queue_states',
            (record) => record['status'] == 'warning',
          );

          expect(QueueEffect.of(stalled), QueueEffect.needsAttention);
          for (final fixture in ['queue', 'queue_activity', 'queue_states']) {
            for (final item in await _queue(service, fixture)) {
              if (item.id == stalled.id) continue;
              final healthy =
                  item.status != QueueStatus.warning &&
                  item.severity == QueueSeverity.ok;
              if (healthy) {
                expect(
                  QueueEffect.of(item),
                  isNot(QueueEffect.needsAttention),
                  reason: '$fixture ${item.id}',
                );
              }
            }
          }
        },
      );

      test(
        'a download that will not import is flagged while it downloads',
        () async {
          final recorded = _record(
            service,
            'queue_activity',
            (record) =>
                record['status'] == 'completed' &&
                record['trackedDownloadStatus'] == 'warning' &&
                (record['statusMessages']! as List<Object?>).isNotEmpty,
          );

          final item = await _changed(service, 'queue_activity', {
            ...recorded,
            'status': 'downloading',
            'trackedDownloadState': 'downloading',
          });

          expect(item.severity, QueueSeverity.warning);
          expect(item.messages, isNotEmpty);
          expect(QueueEffect.of(item), QueueEffect.needsAttention);
          expect(
            QueueEffect.of(
              await _changed(service, 'queue_activity', {
                ...recorded,
                'status': 'downloading',
                'trackedDownloadState': 'downloading',
                'trackedDownloadStatus': 'ok',
              }),
            ),
            QueueEffect.downloading,
          );
        },
      );

      test(
        'a recorded healthy download is flagged only by its status',
        () async {
          final healthy = _record(
            service,
            'queue_states',
            (record) =>
                record['status'] == 'downloading' &&
                record['trackedDownloadStatus'] == 'ok',
          );

          for (final (status, effect) in [
            ('failed', QueueEffect.needsAttention),
            ('downloadClientUnavailable', QueueEffect.needsAttention),
            ('fallback', QueueEffect.downloading),
            ('downloading', QueueEffect.downloading),
          ]) {
            final item = await _changed(service, 'queue_states', {
              ...healthy,
              'status': status,
            });
            expect(QueueEffect.of(item), effect, reason: status);
          }
        },
      );

      test('an edited copy of a recorded fixture: the badge counts what '
          'needs attention and a failed entry is never downloading, even '
          'while importing', () async {
        for (final fixture in ['queue', 'queue_activity', 'queue_states']) {
          for (final record in service.records(fixture)) {
            for (final (status, tracked) in [
              ('failed', record['trackedDownloadState']),
              ('failed', 'importing'),
              ('downloadClientUnavailable', 'importing'),
              ('completed', 'importing'),
              ('downloading', 'importing'),
            ]) {
              final item = await _changed(service, fixture, {
                ...record,
                'status': status,
                'trackedDownloadState': tracked,
              });
              final alerts = QueueAlerts.of([item]);
              expect(
                alerts.warnings + alerts.errors,
                QueueEffect.of(item) == QueueEffect.needsAttention ? 1 : 0,
                reason: '$fixture $status $tracked',
              );
              final broken =
                  status == 'failed' || status == 'downloadClientUnavailable';
              if (broken) {
                expect(
                  QueueEffect.of(item),
                  isNot(QueueEffect.downloading),
                  reason: '$fixture ${item.id} $status $tracked',
                );
              }
              if (status == 'failed' && tracked == 'importing') {
                expect(QueueEffect.of(item), QueueEffect.needsAttention);
                expect(QueueEffect.severityOf(item), QueueSeverity.error);
              }
              if (!broken && tracked == 'importing') {
                expect(QueueEffect.of(item), QueueEffect.downloading);
              }
            }
          }
        }
      });

      test('a delayed usenet release', () async {
        final item = await _item(
          service,
          'queue_activity',
          (record) =>
              record['status'] == 'delay' && record['protocol'] == 'usenet',
        );

        expect(item.status, QueueStatus.delayed);
        expect(item.protocol, DownloadProtocol.usenet);
        expect(item.downloadId, isNull);
      });

      test('import pending', () async {
        final item = await _item(
          service,
          'queue_activity',
          (record) => record['trackedDownloadState'] == 'importPending',
        );

        expect(item.trackedState, TrackedState.importPending);
        expect(item.needsManualImport, isTrue);
      });

      test('a status message without messages', () async {
        bool test(Map<String, Object?> record) =>
            (record['statusMessages'] as List<Object?>?)?.length == 3;
        final entries =
            (_record(service, 'queue_activity', test)['statusMessages']!
                    as List<Object?>)
                .cast<JsonObject>();
        expect(entries.first['messages'], isEmpty);

        final item = await _item(service, 'queue_activity', test);

        expect(item.messages, [
          entries.first['title'],
          for (final entry in entries.skip(1))
            ...entry['messages']! as List<Object?>,
        ]);
      });

      test('past its end answers an earlier page', () {
        final recorded = service.object('queue_past_end');

        final reply = page(
          ServiceRequest(
            HttpMethod.get,
            'api/v3/queue',
            query: const {
              'page': ['99'],
              'pageSize': ['3'],
            },
          ),
          List.filled(recorded['totalRecords']! as int, 0),
        );

        expect(recorded['page'], 3);
        expect(reply.body, contains('"page":3,'));
      });
    });

    group('${service.name} recorded history events', () {
      test('maps renames, deletions and ignored downloads', () async {
        final server = FakeServer.paths({
          'history': service.fixture('history_activity'),
        });

        final events = (await value(service.client(server).history())).items;

        final types = {
          for (final record in service.records('history_activity'))
            record['eventType']! as String: events
                .singleWhere((event) => event.id == record['id'])
                .eventType,
        };
        expect(types, {
          'grabbed': HistoryEventType.grabbed,
          'downloadFolderImported': HistoryEventType.imported,
          'downloadFailed': HistoryEventType.failed,
          'downloadIgnored': HistoryEventType.ignored,
          if (service == radarr) ...{
            'movieFileRenamed': HistoryEventType.renamed,
            'movieFileDeleted': HistoryEventType.deleted,
          } else ...{
            'episodeFileRenamed': HistoryEventType.renamed,
            'episodeFileDeleted': HistoryEventType.deleted,
          },
        });
      });
    });
  }
}

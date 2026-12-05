import 'dart:convert';

import 'package:core/core.dart';
import 'package:radarr/radarr_module.dart';

import 'library_support.dart';

String get matchedDownload =>
    records(fixture('manualimport')).first['downloadId']! as String;

String get unmatchedDownload =>
    records(fixture('manualimport_unmatched')).single['downloadId']! as String;

List<Map<String, Object?>> pageRecords(String name) =>
    records((fixture(name)! as Map<String, Object?>)['records']);

QueueItem waiting(String? downloadId) => QueueItem(
  id: 1,
  title: 'Some.Release-GRP',
  status: QueueStatus.completed,
  trackedState: TrackedState.importBlocked,
  severity: QueueSeverity.warning,
  progress: 1,
  sizeLeft: 0,
  protocol: DownloadProtocol.torrent,
  downloadId: downloadId,
  needsManualImport: true,
);

class ActivityRadarr extends FakeRadarr {
  Result<ServiceResponse, HttpError>? writesFail;

  List<ServiceRequest> get writes => [
    for (final request in requests)
      if (request.method != HttpMethod.get) request,
  ];

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    final replaced =
        down ??
        (request.method == HttpMethod.get ? null : writesFail) ??
        answers[request.path];
    return replaced ??
        _recorded(request) ??
        failedAnswer(const NotFound(), status: 404);
  }

  Result<ServiceResponse, HttpError>? _recorded(ServiceRequest request) {
    final path = request.path.replaceFirst('api/v3/', '');
    final read = request.method == HttpMethod.get;
    final post = request.method == HttpMethod.post;
    final delete = request.method == HttpMethod.delete;
    if (read) {
      switch (path) {
        case 'queue':
          return jsonAnswer(fixture('queue_activity'));
        case 'history':
          return jsonAnswer(fixture('history_activity'));
        case 'history/since' || 'qualitydefinition' || 'language':
          return jsonAnswer(fixture(path.replaceAll('/', '_')));
        case 'blocklist':
          return jsonAnswer(fixture('blocklist'));
        case 'manualimport':
          final download = request.query['downloadId']?.single;
          if (download == matchedDownload) {
            return jsonAnswer(fixture('manualimport'));
          }
          if (download == unmatchedDownload) {
            return jsonAnswer(fixture('manualimport_unmatched'));
          }
      }
    } else if (post) {
      if (path == 'manualimport') {
        return jsonAnswer(fixture('manualimport_reprocess'));
      }
      if (path == 'command') {
        return Ok(
          ServiceResponse(
            statusCode: 201,
            bytes: utf8.encode(jsonEncode(fixture('command_manualimport'))),
            headers: const {
              'content-type': ['application/json; charset=utf-8'],
            },
          ),
        );
      }
      if (path.startsWith('queue/grab/') ||
          path.startsWith('history/failed/')) {
        return textAnswer('{}');
      }
    } else if (delete) {
      if (path == 'queue/bulk' || path == 'blocklist/bulk') {
        return textAnswer('{}');
      }
      if (path.startsWith('queue/') || path.startsWith('blocklist/')) {
        return textAnswer('');
      }
    }
    return null;
  }
}

class Activity {
  Activity() : this._(ActivityRadarr());

  Activity._(this.server) : _harness = Harness(server);

  final ActivityRadarr server;
  final Harness _harness;

  QueueProvider get queue =>
      RadarrModule().capability<QueueProvider>(_harness.context)!;

  HistoryProvider get history => _harness.history;
}

Object? sent(ServiceRequest request) => (request.body! as JsonBody).value;

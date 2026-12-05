library;

import 'fake_server.dart';

class FakeServarr {
  FakeServarr({
    required this.appName,
    required this.apiKey,
    required this.version,
    Map<String, Object?>? answers,
  }) : answers = {...?answers};

  final String appName;

  String apiKey;

  final String version;

  final Map<String, Object?> answers;

  Reply call(ReceivedRequest request) {
    if (request.headers['x-api-key'] != apiKey) return const Reply(401);
    const base = '/api/v3/';
    if (request.method != 'GET' || !request.path.startsWith(base)) {
      return const Reply(404);
    }
    final path = request.path.substring(base.length);
    if (path == 'system/status') {
      return Reply.json({'appName': appName, 'version': version});
    }
    if (answers.containsKey(path)) return Reply.json(answers[path]);
    return const Reply(404);
  }
}

Map<String, Object?> page(List<Object?> records) => {
  'page': 1,
  'pageSize': 250,
  'totalRecords': records.length,
  'records': records,
};

FakeServarr fakeRadarr({
  required String apiKey,
  String version = '5.20.0.1000',
  List<String> movies = const [],
  List<Map<String, Object?>> queue = const [],
}) => FakeServarr(
  appName: 'Radarr',
  apiKey: apiKey,
  version: version,
  answers: {
    'movie': [
      for (final (index, title) in movies.indexed)
        {
          'id': index + 1,
          'title': title,
          'sortTitle': title.toLowerCase(),
          'year': 2020,
          'monitored': true,
          'hasFile': true,
          'isAvailable': true,
        },
    ],
    'queue': page(queue),
    'queue/details': queue,
    'history': page(const []),
    'history/since': const <Object?>[],
    'calendar': const <Object?>[],
    'diskspace': const <Object?>[],
    'qualityprofile': const <Object?>[],
    'rootfolder': const <Object?>[],
    'tag': const <Object?>[],
    'health': const <Object?>[],
  },
);

Map<String, Object?> halfDoneDownload(String title) => {
  'id': 1,
  'movieId': 1,
  'title': title,
  'status': 'downloading',
  'trackedDownloadStatus': 'ok',
  'trackedDownloadState': 'downloading',
  'size': 2000000000,
  'sizeleft': 1000000000,
  'protocol': 'torrent',
};

FakeServarr fakeSonarr({
  required String apiKey,
  String version = '4.0.9.2000',
}) => FakeServarr(
  appName: 'Sonarr',
  apiKey: apiKey,
  version: version,
  answers: {
    'series': const <Object?>[],
    'queue': page(const []),
    'queue/details': const <Object?>[],
    'history': page(const []),
    'history/since': const <Object?>[],
    'calendar': const <Object?>[],
    'diskspace': const <Object?>[],
    'qualityprofile': const <Object?>[],
    'rootfolder': const <Object?>[],
    'tag': const <Object?>[],
    'health': const <Object?>[],
  },
);

Handler fakeQbittorrent({required String apiKey}) => (request) {
  if (request.headers['authorization'] != 'Bearer $apiKey') {
    return const Reply(403);
  }
  if (request.path == '/api/v2/app/version') {
    return const Reply(200, body: 'v5.3.1');
  }
  return const Reply(404);
};

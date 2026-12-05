library;

import 'fake_activity.dart';
import 'fake_server.dart';
import 'fake_services.dart';

class FakeOverview {
  FakeOverview.movies({required String apiKey})
    : activity = FakeActivity.movies(apiKey: apiKey);

  FakeOverview.series({required String apiKey})
    : activity = FakeActivity.series(apiKey: apiKey);

  final FakeActivity activity;

  bool get movies => activity.movies;

  final calendar = <Map<String, Object?>>[];

  final health = <Map<String, Object?>>[];
  final disks = <Map<String, Object?>>[];

  final missing = <Map<String, Object?>>[];
  final cutoff = <Map<String, Object?>>[];

  void release(int id, String title, {DateTime? day, DateTime? airs}) {
    calendar.add({
      'id': id,
      'title': title,
      'monitored': true,
      'hasFile': false,
      'isAvailable': true,
      if (movies)
        'inCinemas': _date(day!)
      else ...{
        'seriesId': 1,
        'seasonNumber': 1,
        'episodeNumber': id,
        'airDateUtc': airs!.toUtc().toIso8601String(),
        'series': {'id': 1, 'title': 'Harbor Lights'},
      },
    });
  }

  void imported(int id, String title, DateTime at, {int itemId = 1}) =>
      activity.event(
        id,
        'downloadFolderImported',
        '$title.release.name',
        at,
        more: {
          if (movies) ...{
            'movieId': itemId,
            'movie': {'id': itemId, 'title': title},
          } else ...{
            'episodeId': itemId,
            'series': {'id': 1, 'title': title},
            'episode': {
              'id': itemId,
              'seasonNumber': 1,
              'episodeNumber': itemId,
              'title': 'Pilot',
            },
          },
        },
      );

  void problem(String kind, String message, {String? help}) => health.add({
    'source': 'Check$kind',
    'type': kind,
    'message': message,
    'wikiUrl': ?help,
  });

  void disk(String path, {required int free, required int total}) =>
      disks.add({'path': path, 'freeSpace': free, 'totalSpace': total});

  void want(List<Map<String, Object?>> list, int id, String title) {
    list.add({
      'id': id,
      'title': movies ? title : 'Episode $id',
      'sortTitle': title.toLowerCase(),
      'year': 2020,
      'monitored': true,
      'hasFile': identical(list, cutoff),
      'isAvailable': true,
      if (!movies) ...{
        'seriesId': 1,
        'seasonNumber': 1,
        'episodeNumber': id,
        'airDateUtc': '2020-01-01T12:00:00Z',
        'series': {'id': 1, 'title': title},
      },
      'images': const <Object?>[],
    });
  }

  Reply call(ReceivedRequest request) {
    if (request.method == 'GET' &&
        request.headers['x-api-key'] == activity.apiKey) {
      switch (request.path) {
        case '/api/v3/calendar':
          final start = DateTime.parse(request.query['start']!.single);
          final end = DateTime.parse(request.query['end']!.single);
          bool inWindow(Map<String, Object?> record) {
            for (final field in ['inCinemas', 'airDateUtc']) {
              if (record[field] case final String written) {
                final date = DateTime.parse(written);
                if (!date.isBefore(start) && date.isBefore(end)) return true;
              }
            }
            return false;
          }

          return Reply.json([
            for (final record in calendar)
              if (inWindow(record)) record,
          ]);
        case '/api/v3/health':
          return Reply.json(health);
        case '/api/v3/diskspace':
          return Reply.json(disks);
        case '/api/v3/wanted/missing':
          return Reply.json(page(missing));
        case '/api/v3/wanted/cutoff':
          return Reply.json(page(cutoff));
        case '/api/v3/history/since':
          final since = DateTime.parse(request.query['date']!.single);
          return Reply.json([
            for (final record in activity.history)
              if (record['eventType'] == 'downloadFolderImported' &&
                  !DateTime.parse(record['date']! as String).isBefore(since))
                record,
          ]);
      }
    }
    return activity.call(request);
  }

  Map<String, List<String>> lastQuery(FakeServer server, String path) => server
      .requests
      .lastWhere((request) => request.path == '/api/v3/$path')
      .query;

  static String _date(DateTime day) =>
      DateTime.utc(day.year, day.month, day.day).toIso8601String();
}

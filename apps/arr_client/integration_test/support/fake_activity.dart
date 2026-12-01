/// A Radarr and a Sonarr as far as Activity goes: their queue, manual import,
/// history and blocklist, and what the pages of a movie, a series and an
/// episode read. Each keeps what it is sent and remembers every change.
///
/// Nothing is in the queue, the history or the blocklist until a test puts it
/// there, with [FakeActivity.download], [FakeActivity.event] and
/// [FakeActivity.block].
library;

import 'dart:convert';

import 'fake_server.dart';
import 'fake_services.dart';

/// A change the server received: its method and path below `/api/v3/`, its
/// query and its body.
typedef Change = ({String line, Map<String, String> query, Object? body});

class FakeActivity {
  FakeActivity.movies({required this.apiKey}) : movies = true;

  FakeActivity.series({required this.apiKey}) : movies = false;

  final String apiKey;

  /// Whether it is the Radarr; otherwise the Sonarr.
  final bool movies;

  String get product => movies ? 'Radarr' : 'Sonarr';
  String get type => product.toLowerCase();
  String get version => movies ? '5.20.0.1000' : '4.0.9.2000';

  /// In the order they were added, as are the history and the blocklist.
  final queue = <Map<String, Object?>>[];
  final history = <Map<String, Object?>>[];
  final blocklist = <Map<String, Object?>>[];

  /// The files a manual import of any download offers.
  final importFiles = <Map<String, Object?>>[];

  /// Every change received, oldest first.
  final changes = <Change>[];

  /// The movies, or the series, by id from 1.
  List<(String, int)> get titles => movies
      ? const [('Amber Anchor', 2001), ('Brisk Badger', 2002)]
      : const [('Harbor Lights', 2010), ('Iron Orchard', 2012)];

  /// The episodes of series 1, by id from 1.
  static const episodeTitles = ['First Light', 'Second Light', 'Third Light'];

  static Map<String, Object?> quality(int id, String name) => {
    'quality': {'id': id, 'name': name},
  };

  /// A quality as `qualitydefinition` has it, which a correction sends whole.
  static Map<String, Object?> definition(int id, String name, int lines) => {
    'id': id,
    'name': name,
    'source': 'webdl',
    'resolution': lines,
  };

  static const english = {'id': 1, 'name': 'English'};
  static const german = {'id': 4, 'name': 'German'};

  /// Puts a download in the queue; [more] adds to or replaces its fields.
  Map<String, Object?> download(
    int id,
    String title, {
    Map<String, Object?> more = const {},
  }) {
    final record = <String, Object?>{
      'id': id,
      if (movies) 'movieId': 1 else ...{'seriesId': 1, 'episodeId': 1},
      'title': title,
      'status': 'downloading',
      'trackedDownloadStatus': 'ok',
      'trackedDownloadState': 'downloading',
      'size': 2000000000,
      'sizeleft': 1000000000,
      'protocol': 'torrent',
      'quality': quality(7, 'Bluray-1080p'),
      'downloadClient': 'qBittorrent',
      'downloadId': '$type-$id',
      ...more,
    };
    queue.add(record);
    return record;
  }

  /// Puts a release that is held back in the queue: nothing is downloaded.
  void delayed(int id, String title) => download(
    id,
    title,
    more: {'status': 'delay', 'downloadId': null, 'sizeleft': 2000000000},
  );

  /// Puts an event in the history, of movie 1 or of episode 1.
  void event(
    int id,
    String eventType,
    String title,
    DateTime date, {
    Map<String, Object?> more = const {},
  }) => history.add({
    'id': id,
    if (movies) 'movieId': 1 else ...{'seriesId': 1, 'episodeId': 1},
    'eventType': eventType,
    'date': date.toUtc().toIso8601String(),
    'sourceTitle': title,
    'quality': quality(7, 'Bluray-1080p'),
    'downloadId': '$type-event-$id',
    ...more,
  });

  /// Puts a release on the blocklist.
  void block(int id, String title, DateTime date, String reason) =>
      blocklist.add({
        'id': id,
        if (movies)
          'movieId': 1
        else ...{
          'seriesId': 1,
          'episodeIds': [1],
        },
        'sourceTitle': title,
        'date': date.toUtc().toIso8601String(),
        'message': reason,
        'quality': quality(7, 'Bluray-1080p'),
        'protocol': 'torrent',
      });

  Map<String, Object?> _item(int id) {
    final (title, year) = titles[id - 1];
    return {
      'id': id,
      'title': title,
      'sortTitle': title.toLowerCase(),
      'year': year,
      'monitored': true,
      'overview': 'An overview of $title.',
      'path': '/fake/library/$title',
      'qualityProfileId': 1,
      'images': const <Object?>[],
      if (movies) ...{
        'hasFile': false,
        'isAvailable': true,
      } else ...{
        'status': 'continuing',
        'seriesType': 'standard',
        'statistics': {'episodeCount': 3, 'episodeFileCount': 0},
        'seasons': [
          {'seasonNumber': 1, 'monitored': true},
        ],
      },
    };
  }

  Map<String, Object?> _episode(int id) => {
    'id': id,
    'seriesId': 1,
    'seasonNumber': 1,
    'episodeNumber': id,
    'title': episodeTitles[id - 1],
    'airDateUtc': '2010-01-0${id}T12:00:00Z',
    'monitored': true,
    'hasFile': false,
  };

  Reply call(ReceivedRequest request) {
    if (request.headers['x-api-key'] != apiKey) return const Reply(401);
    const base = '/api/v3/';
    if (!request.path.startsWith(base)) return const Reply(404);
    final path = request.path.substring(base.length);
    final query = {
      for (final MapEntry(:key, :value) in request.query.entries)
        key: value.join(','),
    };
    if (request.method == 'GET') return _read(path, query);

    final Object? body = request.body.isEmpty ? null : jsonDecode(request.body);
    changes.add((line: '${request.method} $path', query: query, body: body));
    return _write(request.method, path, body);
  }

  Reply _read(String path, Map<String, String> query) {
    bool ofEpisode(Map<String, Object?> record) =>
        query['episodeId'] == null ||
        '${record['episodeId']}' == query['episodeId'];
    // Newest first only where asked, as the services sort.
    List<Map<String, Object?>> sorted(List<Map<String, Object?>> records) =>
        query['sortKey'] == 'date' && query['sortDirection'] == 'descending'
        ? ([...records]..sort(
            (a, b) => (b['date']! as String).compareTo(a['date']! as String),
          ))
        : records;

    switch (path) {
      case 'system/status':
        return Reply.json({'appName': product, 'version': version});
      case 'movie' when movies:
      case 'series' when !movies:
        return Reply.json([
          for (var id = 1; id <= titles.length; id++) _item(id),
        ]);
      case 'movie/1' when movies:
      case 'series/1' when !movies:
        return Reply.json(_item(1));
      case 'episode' when !movies:
        final one = query['episodeIds'];
        return Reply.json(
          one != null
              ? [
                  {..._episode(int.parse(one)), 'series': _item(1)},
                ]
              : [
                  if (query['seriesId'] == '1')
                    for (var id = 1; id <= episodeTitles.length; id++)
                      _episode(id),
                ],
        );
      case 'moviefile' || 'credit' when movies:
      case 'episodefile' when !movies:
        return Reply.json(const <Object?>[]);
      case 'queue':
        return Reply.json(page(queue));
      case 'queue/details':
        return Reply.json(queue);
      case 'history':
        // 3 is how the imports alone are asked for.
        final events = history.where(
          (record) =>
              ofEpisode(record) &&
              (query['eventType'] != '3' ||
                  record['eventType'] == 'downloadFolderImported'),
        );
        return Reply.json(page(sorted(events.toList())));
      // An item's history, which the services do not page or sort for the app.
      case 'history/movie' when movies:
      case 'history/series' when !movies:
        return Reply.json(history);
      case 'history/since':
      case 'calendar' || 'diskspace' || 'health' || 'rootfolder' || 'tag':
        return Reply.json(const <Object?>[]);
      case 'blocklist':
        return Reply.json(page(sorted(blocklist)));
      case 'qualityprofile':
        return Reply.json([
          {'id': 1, 'name': 'HD'},
        ]);
      case 'qualitydefinition':
        return Reply.json([
          for (final (id, name, lines) in const [
            (5, 'WEBDL-720p', 720),
            (3, 'WEBDL-1080p', 1080),
          ])
            {'id': id, 'quality': definition(id, name, lines), 'title': name},
        ]);
      case 'language':
        return Reply.json([
          {'id': -1, 'name': 'Any'},
          english,
          german,
        ]);
      case 'manualimport':
        return Reply.json(importFiles);
    }
    if (RegExp(r'^command/(\d+)$').firstMatch(path) case final match?) {
      return Reply.json({
        'id': int.parse(match[1]!),
        'name': 'ManualImport',
        'status': 'completed',
        'result': 'successful',
      });
    }
    return const Reply(404);
  }

  /// The server's answer to files it is asked to evaluate again: what was
  /// sent, matched, and with nothing left to reject.
  Map<String, Object?> _reprocessed(Map<String, Object?> sent) => {
    'id': ?sent['id'],
    'path': sent['path'],
    'quality': sent['quality'],
    'languages': sent['languages'],
    if (movies)
      'movie': {'id': sent['movieId']}
    else ...{
      'seriesId': sent['seriesId'],
      'seasonNumber': 1,
      'episodes': [
        for (final id in sent['episodeIds']! as List<Object?>) {'id': id},
      ],
    },
    'rejections': const <Object?>[],
  };

  Reply _write(String method, String path, Object? body) {
    final id = int.tryParse(path.split('/').last);
    Reply ok() => Reply.json(const <String, Object?>{});
    List<Object?> ids() => (body! as Map)['ids'] as List<Object?>;

    switch ((method, path)) {
      case ('DELETE', 'queue/bulk'):
        final removed = ids();
        queue.removeWhere((entry) => removed.contains(entry['id']));
        return ok();
      case ('DELETE', _) when path == 'queue/$id':
        queue.removeWhere((entry) => entry['id'] == id);
        return ok();
      case ('POST', _) when path == 'queue/grab/$id':
        queue.singleWhere((entry) => entry['id'] == id)
          ..['status'] = 'downloading'
          ..['downloadId'] = '$type-$id';
        return ok();
      case ('POST', 'manualimport'):
        return Reply.json([
          for (final file in body! as List<Object?>)
            _reprocessed(file! as Map<String, Object?>),
        ], status: 202);
      case ('POST', 'command'):
        return Reply.json({
          'id': 1,
          'name': (body! as Map)['name'],
          'status': 'queued',
        }, status: 201);
      case ('POST', _) when path == 'history/failed/$id':
        return ok();
      case ('DELETE', 'blocklist/bulk'):
        final removed = ids();
        blocklist.removeWhere((entry) => removed.contains(entry['id']));
        return ok();
      case ('DELETE', _) when path == 'blocklist/$id':
        blocklist.removeWhere((entry) => entry['id'] == id);
        return ok();
    }
    return const Reply(404);
  }
}

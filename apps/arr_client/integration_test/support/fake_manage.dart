/// A Radarr or Sonarr whose library is managed: it makes the changes it is
/// asked for, so that a later read shows them, keeps every change received in
/// [FakeManaged.writes] and runs the tasks it is given for as long as
/// [FakeManaged.task] says.
///
/// A Sonarr's every series has the seasons 1 and 2. The first series has the
/// episodes 101 and 102 in season 1, and 201 in season 2; episode 101 has the
/// file 21. A Radarr's first movie has the file 11.
library;

import 'dart:convert';

import 'fake_server.dart';
import 'fake_services.dart';

/// A change the server received: its method and path below `/api/v3/`, its
/// query and its body.
typedef ManageWrite = ({
  String line,
  Map<String, String> query,
  Map<String, Object?>? body,
});

/// [record] as it is now, which a later change does not touch.
Map<String, Object?> copyOf(Map<String, Object?> record) =>
    jsonDecode(jsonEncode(record)) as Map<String, Object?>;

class FakeManaged {
  FakeManaged.radarr({required String apiKey, required List<String> titles})
    : series = false,
      _service = fakeRadarr(apiKey: apiKey) {
    _setUp(titles);
  }

  FakeManaged.sonarr({required String apiKey, required List<String> titles})
    : series = true,
      _service = fakeSonarr(apiKey: apiKey) {
    _setUp(titles);
  }

  final bool series;
  final FakeServarr _service;

  /// The movies or series, with ids from 1 in the order of their titles.
  final items = <Map<String, Object?>>[];

  final episodes = <Map<String, Object?>>[];
  final _files = <Map<String, Object?>>[];

  /// Every change received, oldest first, also those refused.
  final writes = <ManageWrite>[];

  /// If set, the next change is refused with this message and not made.
  String? refuseNext;

  /// What the server says of a task it is asked about.
  Map<String, Object?> task = {'status': 'completed', 'result': 'successful'};

  /// The queries of the release searches received, oldest first.
  final searches = <Map<String, String>>[];

  var _command = 0;
  final _commands = <int, String>{};

  String get _items => series ? 'series' : 'movie';
  String get _file => series ? 'episodefile' : 'moviefile';

  Map<String, Object?> item(int id) =>
      items.singleWhere((record) => record['id'] == id);

  Map<String, Object?> episode(int id) =>
      episodes.singleWhere((record) => record['id'] == id);

  void _setUp(List<String> titles) {
    _service.answers.addAll({
      'qualityprofile': [
        {'id': 1, 'name': 'HD'},
        {'id': 2, 'name': 'Ultra'},
      ],
      'tag': [
        {'id': 3, 'label': 'family'},
        {'id': 4, 'label': 'kids'},
      ],
      'credit': const <Object?>[],
      'history/movie': const <Object?>[],
      'history/series': const <Object?>[],
    });
    final folder = series ? '/fake/series' : '/fake/movies';
    for (final (index, title) in titles.indexed) {
      items.add({
        'id': index + 1,
        'title': title,
        'sortTitle': title.toLowerCase(),
        'year': 2001 + index,
        'overview': 'An overview of $title.',
        'images': const <Object?>[],
        'monitored': true,
        'qualityProfileId': 1,
        'tags': [3],
        'path': '$folder/$title',
        // A field the app knows nothing about, which an edit must keep.
        'serverNote': 'kept',
        if (series) ...{
          'status': 'continuing',
          'seriesType': 'standard',
          'seasonFolder': true,
          'seasons': [
            for (final number in [1, 2])
              {
                'seasonNumber': number,
                'monitored': true,
                'statistics': {
                  'episodeCount': 1,
                  'episodeFileCount': 0,
                  'totalEpisodeCount': 1,
                },
              },
          ],
        } else ...{
          'status': 'released',
          'minimumAvailability': 'released',
          'isAvailable': true,
          'hasFile': index == 0,
        },
      });
    }
    if (series) {
      for (final (id, season, number, title) in [
        (101, 1, 1, 'Pilot'),
        (102, 1, 2, 'Second Light'),
        (201, 2, 1, 'Return'),
      ]) {
        episodes.add({
          'id': id,
          'seriesId': 1,
          'seasonNumber': season,
          'episodeNumber': number,
          'title': title,
          'overview': 'An overview of $title.',
          'monitored': true,
          'hasFile': id == 101,
          'airDateUtc': '2020-01-0${number}T20:00:00Z',
        });
      }
    }
    _files.add({
      'id': series ? 21 : 11,
      if (series) 'seriesId': 1 else 'movieId': 1,
      'path': series
          ? '$folder/${titles.first}/S01E01.mkv'
          : '$folder/${titles.first}/film.mkv',
      'size': 3000000,
      'quality': _quality(1, 'HD-1080p'),
    });
  }

  /// The path of the only file.
  String get filePath => _files.single['path']! as String;

  Reply call(ReceivedRequest request) {
    // The key is checked by the service, also of what is answered here.
    final plain = _service(request);
    if (plain.status == 401) return plain;
    final path = request.path.replaceFirst('/api/v3/', '');
    final query = {
      for (final MapEntry(:key, :value) in request.query.entries)
        key: value.join(','),
    };
    if (request.method == 'GET') return _read(path, query) ?? plain;

    final body = request.body.isEmpty
        ? null
        : jsonDecode(request.body) as Map<String, Object?>;
    writes.add((line: '${request.method} $path', query: query, body: body));
    if (refuseNext case final message?) {
      refuseNext = null;
      return Reply.json([
        {'errorMessage': message},
      ], status: 400);
    }
    return _write(request.method, path, body ?? const {});
  }

  Reply? _read(String path, Map<String, String> query) {
    if (path == _items) return Reply.json(items.map(_shown).toList());
    for (final record in items) {
      if (path == '$_items/${record['id']}') return Reply.json(_shown(record));
    }
    if (path.startsWith('$_items/')) return const Reply(404);
    if (path == _file) {
      final of = series ? 'seriesId' : 'movieId';
      return Reply.json([
        for (final file in _files)
          if ('${file[of]}' == query[of]) file,
      ]);
    }
    if (series && path == 'episode') {
      final one = query['episodeIds'];
      return Reply.json([
        for (final record in episodes)
          if (one == null
              ? '${record['seriesId']}' == query['seriesId']
              : '${record['id']}' == one)
            {
              ...record,
              if (record['hasFile'] == true) 'episodeFile': _files.single,
              if (one != null) 'series': item(record['seriesId']! as int),
            },
      ]);
    }
    if (path == 'release') {
      searches.add(query);
      return Reply.json(_releases);
    }
    if (RegExp(r'^command/(\d+)$').firstMatch(path) case final match?) {
      final id = int.parse(match[1]!);
      return Reply.json({'id': id, 'name': _commands[id], ...task});
    }
    return null;
  }

  /// The record [id] as the server gives it now, which a later change does not
  /// touch: what an edit writes back.
  Map<String, Object?> served(int id) => copyOf(_shown(item(id)));

  /// A record as the server lists it, a movie with its file.
  Map<String, Object?> _shown(Map<String, Object?> record) => {
    ...record,
    if (!series && record['hasFile'] == true) 'movieFile': _files.single,
  };

  /// Torrent, Usenet and one the server could not match, in its ranking.
  static final _releases = <Map<String, Object?>>[
    {
      'guid': 'alpha',
      'indexerId': 1,
      'indexer': 'Fake Indexer',
      'title': 'Alpha.Release',
      'protocol': 'torrent',
      'size': 500000000,
      'ageHours': 48,
      'quality': _quality(1, 'HD-1080p'),
      'languages': [
        {'id': 1, 'name': 'English'},
      ],
      'seeders': 12,
      'leechers': 3,
      'customFormatScore': 10,
      'rejections': const <Object?>[],
      'downloadAllowed': true,
    },
    {
      'guid': 'bravo',
      'indexerId': 2,
      'indexer': 'Other Indexer',
      'title': 'Bravo.Release',
      'protocol': 'usenet',
      'size': 900000000,
      'ageHours': 240,
      'quality': _quality(2, 'UHD-2160p'),
      'languages': [
        {'id': 4, 'name': 'German'},
      ],
      'customFormatScore': 50,
      'rejections': ['Not enough free space', 'Quality is not wanted'],
      'downloadAllowed': true,
    },
    {
      'guid': 'charlie',
      'indexerId': 1,
      'indexer': 'Fake Indexer',
      'title': 'Charlie.Release',
      'protocol': 'torrent',
      'size': 100000000,
      'ageHours': 1,
      'quality': _quality(1, 'HD-1080p'),
      'languages': [
        {'id': 1, 'name': 'English'},
      ],
      'seeders': 40,
      'leechers': 0,
      'customFormatScore': -5,
      'rejections': const <Object?>[],
      'downloadAllowed': false,
    },
  ];

  static Map<String, Object?> _quality(int id, String name) => {
    'quality': {'id': id, 'name': name},
  };

  Reply _write(String method, String path, Map<String, Object?> body) {
    final id = int.tryParse(path.split('/').last);
    Reply ok() => Reply.json(const <String, Object?>{});

    switch ((method, path)) {
      case ('POST', 'command'):
        _commands[++_command] = body['name']! as String;
        return Reply.json({
          'id': _command,
          'name': body['name'],
          'status': 'queued',
        }, status: 201);
      case ('POST', 'release') || ('POST', 'seasonpass'):
        return ok();
      case ('PUT', 'episode/monitor'):
        for (final one in (body['episodeIds']! as List).cast<int>()) {
          episode(one)['monitored'] = body['monitored'];
        }
        return ok();
      case ('PUT', final changed) when changed == '$_items/editor':
        final ids = body[series ? 'seriesIds' : 'movieIds']! as List;
        for (final one in ids.cast<int>()) {
          _editOne(item(one), body);
        }
        return ok();
      case ('PUT', final changed) when changed == '$_items/$id':
        final record = item(id!);
        if (series) _followSeasons(record, body);
        record
          ..clear()
          ..addAll(body)
          // Put there by what serves it.
          ..remove('movieFile');
        return ok();
      case ('DELETE', final deleted) when deleted == '$_items/$id':
        items.removeWhere((record) => record['id'] == id);
        return ok();
      case ('DELETE', final deleted) when deleted == '$_file/$id':
        _files.removeWhere((file) => file['id'] == id);
        if (series) {
          episode(101)['hasFile'] = false;
        } else {
          item(1)['hasFile'] = false;
        }
        return ok();
    }
    return const Reply(404);
  }

  static void _editOne(
    Map<String, Object?> record,
    Map<String, Object?> changes,
  ) {
    for (final field in ['monitored', 'qualityProfileId']) {
      if (changes.containsKey(field)) record[field] = changes[field];
    }
    if (changes['tags'] case final List<Object?> tags) {
      final has = (record['tags']! as List).cast<int>().toSet();
      record['tags'] = switch (changes['applyTags']) {
        'add' => [...has.union(tags.cast<int>().toSet())],
        'remove' => [...has.difference(tags.toSet())],
        _ => tags,
      };
    }
  }

  /// Sonarr monitors the episodes of a season whose monitoring changes.
  void _followSeasons(Map<String, Object?> before, Map<String, Object?> after) {
    Map<Object?, Object?> monitoring(Map<String, Object?> record) => {
      for (final season
          in (record['seasons']! as List).cast<Map<String, Object?>>())
        season['seasonNumber']: season['monitored'],
    };
    final was = monitoring(before);
    for (final MapEntry(key: number, value: monitored) in monitoring(
      after,
    ).entries) {
      if (was[number] == monitored) continue;
      for (final record in episodes) {
        if (record['seriesId'] == before['id'] &&
            record['seasonNumber'] == number) {
          record['monitored'] = monitored;
        }
      }
    }
  }
}

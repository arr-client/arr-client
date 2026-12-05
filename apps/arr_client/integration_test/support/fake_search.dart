library;

import 'dart:convert';

import 'fake_server.dart';
import 'fake_services.dart';

class FakeEntry {
  const FakeEntry(
    this.name, {
    required this.year,
    this.tmdbId = 0,
    this.tvdbId = 0,
  });

  final String name;
  final int year;
  final int tmdbId;
  final int tvdbId;

  String get overview => 'The story of $name.';
}

typedef FakeAdd = ({String path, Map<String, Object?> body});

class FakeCatalogue {
  FakeCatalogue.radarr({
    required String apiKey,
    required this.entries,
    List<FakeEntry> held = const [],
  }) : series = false,
       _service = fakeRadarr(apiKey: apiKey) {
    _setUp(held);
  }

  FakeCatalogue.sonarr({
    required String apiKey,
    required this.entries,
    List<FakeEntry> held = const [],
  }) : series = true,
       _service = fakeSonarr(apiKey: apiKey) {
    _setUp(held);
  }

  static const version = {false: '5.20.0.1000', true: '4.0.9.2000'};

  static const _exists = {
    false: 'MovieExistsValidator',
    true: 'SeriesExistsValidator',
  };

  final bool series;
  final List<FakeEntry> entries;
  final FakeServarr _service;

  final _held = <String, int>{};
  var _nextId = 40;

  final writes = <FakeAdd>[];

  bool searchFails = false;

  String get _items => series ? 'series' : 'movie';

  void _setUp(List<FakeEntry> held) {
    final folder = series ? '/fake/series' : '/fake/movies';
    _service.answers.addAll({
      'rootfolder': [
        {'id': 1, 'path': folder, 'accessible': true, 'freeSpace': 1073741824},
        {'id': 2, 'path': '$folder-two', 'accessible': true},
      ],
      'qualityprofile': [
        {'id': 1, 'name': 'HD'},
        {'id': 2, 'name': 'Ultra'},
      ],
      'tag': [
        {'id': 3, 'label': 'family'},
        {'id': 4, 'label': 'kids'},
      ],
      'moviefile': const <Object?>[],
      'credit': const <Object?>[],
      'history/movie': const <Object?>[],
      'episode': const <Object?>[],
      'episodefile': const <Object?>[],
      'history/series': const <Object?>[],
    });
    held.forEach(hold);
  }

  void hold(FakeEntry entry) => _held[entry.name] = _nextId++;

  Map<String, Object?> record(FakeEntry entry) => {
    'title': entry.name,
    'sortTitle': entry.name.toLowerCase(),
    'year': entry.year,
    'overview': entry.overview,
    'titleSlug': entry.name.toLowerCase().replaceAll(' ', '-'),
    'images': const <Object?>[],
    'tmdbId': entry.tmdbId,
    if (series) ...{
      'tvdbId': entry.tvdbId,
      'seasonFolder': false,
      'seriesType': 'standard',
      'seasons': [
        {'seasonNumber': 1, 'monitored': true},
      ],
    } else
      'minimumAvailability': 'tba',
    'id': ?_held[entry.name],
  };

  Map<String, Object?> _item(FakeEntry entry) => {
    ...record(entry),
    'monitored': true,
    'hasFile': false,
    'isAvailable': true,
    'status': series ? 'continuing' : 'released',
    'qualityProfileId': 1,
    'tags': const <Object?>[],
    'path': '${series ? '/fake/series' : '/fake/movies'}/${entry.name}',
  };

  static List<String> searches(FakeServer server) => [
    for (final request in server.requests)
      if (request.path.endsWith('/lookup')) request.query['term']!.single,
  ];

  Reply call(ReceivedRequest request) {
    final plain = _service(request);
    if (plain.status == 401) return plain;
    final path = request.path.replaceFirst('/api/v3/', '');
    if (request.method != 'GET') {
      final body = request.body.isEmpty
          ? const <String, Object?>{}
          : jsonDecode(request.body) as Map<String, Object?>;
      writes.add((path: '${request.method} $path', body: body));
      return request.method == 'POST' && path == _items
          ? _add(body)
          : const Reply(404);
    }
    if (path == '$_items/lookup') {
      if (searchFails) return const Reply(500);
      return Reply.json(_find(request.query['term']!.single));
    }
    final held = [
      for (final entry in entries)
        if (_held.containsKey(entry.name)) _item(entry),
    ];
    if (path == _items) return Reply.json(held);
    for (final item in held) {
      if (path == '$_items/${item['id']}') return Reply.json(item);
    }
    return plain;
  }

  List<Map<String, Object?>> _find(String term) {
    final byId = RegExp(r'^(tmdb|tvdb):(\d+)$').firstMatch(term);
    return [
      for (final entry in entries)
        if (byId != null
            ? (series ? entry.tvdbId : entry.tmdbId) == int.parse(byId[2]!)
            : entry.name.toLowerCase().contains(term.toLowerCase()))
          record(entry),
    ];
  }

  Reply _add(Map<String, Object?> body) {
    final entry = entries.firstWhere((entry) => entry.name == body['title']);
    if (_held.containsKey(entry.name)) {
      return Reply.json([
        {
          'errorCode': _exists[series],
          'errorMessage': 'This $_items has already been added',
        },
      ], status: 400);
    }
    hold(entry);
    return Reply.json({...body, 'id': _held[entry.name]}, status: 201);
  }
}

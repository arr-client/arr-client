/// A Radarr or Sonarr that is searched and added to: it knows more titles than
/// its library has, finds them by name or by id, takes an add once and has the
/// title from then on. It refuses a title it has as the real servers do. Each
/// change it is asked for is kept in [FakeCatalogue.writes].
library;

import 'dart:convert';

import 'fake_server.dart';
import 'fake_services.dart';

/// A title the server's metadata source knows. Radarr knows it by [tmdbId],
/// Sonarr by [tvdbId].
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

/// What was posted: the path after `/api/v3/` and the JSON of the body.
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

  /// Why Radarr and Sonarr refuse a title they have.
  static const _exists = {
    false: 'MovieExistsValidator',
    true: 'SeriesExistsValidator',
  };

  final bool series;
  final List<FakeEntry> entries;
  final FakeServarr _service;

  /// The library: the id of each title the server has, by name.
  final _held = <String, int>{};
  var _nextId = 40;

  /// Every change asked for, oldest first, also those refused.
  final writes = <FakeAdd>[];

  /// While true, a search is answered with a server error.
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
      // For the screen of a title in the library.
      'moviefile': const <Object?>[],
      'credit': const <Object?>[],
      'history/movie': const <Object?>[],
      'episode': const <Object?>[],
      'episodefile': const <Object?>[],
      'history/series': const <Object?>[],
    });
    held.forEach(hold);
  }

  /// Puts [entry] in the library, as another client would.
  void hold(FakeEntry entry) => _held[entry.name] = _nextId++;

  /// What a search of this server says of [entry]: what the app sends back,
  /// with the choices set in it, to add it.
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
      // A search result says false.
      'seasonFolder': false,
      'seriesType': 'standard',
      'seasons': [
        {'seasonNumber': 1, 'monitored': true},
      ],
    } else
      // The unset value, which a search result has.
      'minimumAvailability': 'tba',
    'id': ?_held[entry.name],
  };

  /// A record of the library.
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

  /// The terms of the searches received, oldest first.
  static List<String> searches(FakeServer server) => [
    for (final request in server.requests)
      if (request.path.endsWith('/lookup')) request.query['term']!.single,
  ];

  Reply call(ReceivedRequest request) {
    // The key is checked by the service, also of what is answered here.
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

  /// By name, or by `tmdb:<id>` or `tvdb:<id>`.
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

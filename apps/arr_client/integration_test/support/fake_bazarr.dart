/// A Bazarr 1.6 with one movie and one series of one episode, in the shapes of
/// the module's recorded fixtures. What it is asked to change, it changes at
/// once, so that the next read shows it.
library;

import 'fake_server.dart';

/// One subtitle language of a title; with a [path], the file that has it.
class FakeSubtitle {
  const FakeSubtitle(
    this.code, {
    this.forced = false,
    this.hi = false,
    this.path,
  });

  final String code;
  final bool forced;
  final bool hi;
  final String? path;

  Map<String, Object?> get json => {
    'code2': code,
    'forced': forced,
    'hi': hi,
    'path': path,
  };
}

/// What a movie or episode lacks and has.
class FakeSubtitled {
  FakeSubtitled({required this.missing, required this.files});

  final List<FakeSubtitle> missing;
  final List<FakeSubtitle> files;
}

/// A request that changes something: what it asked, of what.
typedef FakeWrite = ({
  String method,
  String path,
  Map<String, String> query,
  Map<String, String> form,
});

class FakeBazarr {
  FakeBazarr({
    required this.apiKey,
    required this.radarrId,
    required this.seriesId,
    required this.episodeId,
    required this.movie,
    required this.episode,
  });

  static const version = '1.6.2';
  static const movieTitle = 'Example Movie';
  static const seriesTitle = 'Example Series';
  static const episodeTitle = 'Pilot';

  /// The provider that every manual search finds subtitles at.
  static const provider = 'examplesubs';

  final String apiKey;

  /// The ids Radarr and Sonarr have for the movie, series and episode.
  final int radarrId;
  final int seriesId;
  final int episodeId;

  final FakeSubtitled movie;
  final FakeSubtitled episode;

  /// Every change asked for, oldest first.
  final writes = <FakeWrite>[];

  Reply call(ReceivedRequest request) {
    if (request.headers['x-api-key'] != apiKey) return const Reply(401);
    const base = '/api/';
    // As Bazarr answers a path it does not have.
    const webPage = Reply.webPage('<html><body>Bazarr</body></html>');
    if (!request.path.startsWith(base)) return webPage;
    final path = request.path.substring(base.length);
    final query = {
      for (final MapEntry(:key, :value) in request.query.entries)
        key: value.single,
    };
    if (request.method == 'GET') {
      final answer = _read(path, query);
      return answer == null ? webPage : Reply.json(answer);
    }
    final form = Uri.splitQueryString(request.body);
    writes.add((method: request.method, path: path, query: query, form: form));
    return _write(request.method, path, query, form)
        ? const Reply(204)
        : const Reply(500);
  }

  Map<String, Object?>? _read(String path, Map<String, String> query) {
    Map<String, Object?> list(List<Object?> data) => {
      'data': data,
      'total': data.length,
    };
    // An id the server does not know gets an empty list.
    Map<String, Object?> only(String name, int id, Object? record) =>
        list([if (query[name] == null || query[name] == '$id') record]);

    return switch (path) {
      'system/status' => {
        'data': {'bazarr_version': version},
      },
      'movies' => only('radarrid[]', radarrId, {
        'radarrId': radarrId,
        'title': movieTitle,
        'year': '2020',
        ..._subtitled(movie),
      }),
      'series' => only('seriesid[]', seriesId, {
        'sonarrSeriesId': seriesId,
        'title': seriesTitle,
        'year': '2019',
        'episodeMissingCount': episode.missing.length,
      }),
      'episodes' => only(
        query.containsKey('episodeid[]') ? 'episodeid[]' : 'seriesid[]',
        query.containsKey('episodeid[]') ? episodeId : seriesId,
        {
          'sonarrSeriesId': seriesId,
          'sonarrEpisodeId': episodeId,
          'season': 1,
          'episode': 3,
          'title': episodeTitle,
          ..._subtitled(episode),
        },
      ),
      'movies/wanted' => list([
        if (movie.missing.isNotEmpty)
          {
            'radarrId': radarrId,
            'title': movieTitle,
            'missing_subtitles': [for (final one in movie.missing) one.json],
          },
      ]),
      'episodes/wanted' => list([
        if (episode.missing.isNotEmpty)
          {
            'sonarrSeriesId': seriesId,
            'sonarrEpisodeId': episodeId,
            'seriesTitle': seriesTitle,
            'episode_number': '1x3',
            'episodeTitle': episodeTitle,
            'missing_subtitles': [for (final one in episode.missing) one.json],
          },
      ]),
      'movies/history' => list([
        {
          'radarrId': radarrId,
          'title': movieTitle,
          'description': 'English subtitles downloaded.',
          'language': const FakeSubtitle('en').json,
          'provider': provider,
          'score': '90.0%',
          'timestamp': '2 days ago',
        },
      ]),
      'episodes/history' => list([
        {
          'sonarrSeriesId': seriesId,
          'sonarrEpisodeId': episodeId,
          'seriesTitle': seriesTitle,
          'episode_number': '1x3',
          'episodeTitle': episodeTitle,
          'description': 'English subtitles synchronized.',
          'language': const FakeSubtitle('en').json,
          'provider': null,
          'score': null,
          'timestamp': '3 days ago',
        },
      ]),
      'providers/movies' when query['radarrid'] == '$radarrId' => _candidates(
        'fr',
        forced: false,
      ),
      'providers/episodes' when query['episodeid'] == '$episodeId' =>
        _candidates('it', forced: true),
      _ => null,
    };
  }

  Map<String, Object?> _subtitled(FakeSubtitled title) => {
    'missing_subtitles': [for (final one in title.missing) one.json],
    'subtitles': [for (final one in title.files) one.json],
  };

  Map<String, Object?> _candidates(String code, {required bool forced}) => {
    'data': [
      {
        'provider': provider,
        'language': code,
        'forced': forced ? 'True' : 'False',
        'hearing_impaired': 'False',
        'score': 91.5,
        'matches': ['title', 'release_group'],
        'dont_matches': ['resolution'],
        'original_format': 'False',
        'subtitle': 'token-$code',
      },
    ],
  };

  /// False for a change that the server cannot make.
  bool _write(
    String method,
    String path,
    Map<String, String> query,
    Map<String, String> form,
  ) {
    FakeSubtitled? title(String kind) => switch (kind) {
      'movies' when query['radarrid'] == '$radarrId' => movie,
      'episodes'
          when query['seriesid'] == '$seriesId' &&
              query['episodeid'] == '$episodeId' =>
        episode,
      _ => null,
    };
    bool asked(FakeSubtitle one, String code) =>
        one.code == code &&
        form['forced'] == (one.forced ? 'True' : 'False') &&
        form['hi'] == (one.hi ? 'True' : 'False');

    // The language the title lacked is there now, as a file.
    bool add(FakeSubtitled title, String code) {
      final found = title.missing.where((one) => asked(one, code)).firstOrNull;
      if (found == null) return false;
      title.missing.remove(found);
      title.files.add(
        FakeSubtitle(
          found.code,
          forced: found.forced,
          hi: found.hi,
          path: '/media/downloaded.${found.code}.srt',
        ),
      );
      return true;
    }

    switch ((method, path.split('/'))) {
      case ('PATCH', [final kind, 'subtitles']):
        final of = title(kind);
        return of != null && add(of, form['language'] ?? '');
      case ('POST', ['providers', final kind]):
        final of = title(kind);
        final code = form['subtitle']?.replaceFirst('token-', '');
        return of != null && code != null && add(of, code);
      case ('DELETE', [final kind, 'subtitles']):
        final of = title(kind);
        final file = of?.files
            .where((one) => one.path == form['path'])
            .firstOrNull;
        if (file == null || !asked(file, form['language'] ?? '')) return false;
        of!.files.remove(file);
        of.missing.add(
          FakeSubtitle(file.code, forced: file.forced, hi: file.hi),
        );
        return true;
      case ('PATCH', ['subtitles']):
        // The timing of a file changes, which no read shows.
        return query['action'] == 'sync';
      default:
        return false;
    }
  }
}

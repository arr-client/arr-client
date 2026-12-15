import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../allow_list.dart';

ServiceRequest _send(
  HttpMethod method,
  String path, {
  Map<String, String> query = const {},
  Map<String, String>? form,
}) => ServiceRequest(
  method,
  'api/$path',
  query: {
    for (final MapEntry(:key, :value) in query.entries) key: [value],
  },
  body: form == null ? null : FormBody(form),
);

const _movie = {'radarrid': '1'};
const _episode = {'seriesid': '1', 'episodeid': '2'};
const _language = {'language': 'en', 'forced': 'False', 'hi': 'False'};
const _file = {..._language, 'path': '/a.srt'};
const _candidate = {
  'hi': 'False',
  'forced': 'False',
  'original_format': 'False',
  'provider': 'p',
  'subtitle': 's',
};
const _entry = {'provider': 'p', 'subs_id': 's'};
const _blacklisted = {
  ..._entry,
  'language': 'en',
  'subtitles_path': '/a.en.srt',
};
const _sync = {..._file, 'type': 'movie', 'id': '1'};

void main() {
  test('permits what is listed', () {
    final listed = [
      _send(HttpMethod.get, 'system/status'),
      _send(HttpMethod.get, 'system/health'),
      _send(HttpMethod.get, 'system/tasks'),
      _send(HttpMethod.get, 'system/jobs'),
      _send(HttpMethod.get, 'system/releases'),
      _send(HttpMethod.get, 'system/logs'),
      _send(HttpMethod.get, 'series', query: {'start': '0', 'length': '50'}),
      _send(HttpMethod.get, 'series', query: {'seriesid[]': '1'}),
      _send(HttpMethod.get, 'movies', query: {'start': '0', 'length': '50'}),
      _send(HttpMethod.get, 'movies', query: {'radarrid[]': '1'}),
      _send(HttpMethod.get, 'episodes', query: {'seriesid[]': '1'}),
      _send(HttpMethod.get, 'episodes', query: {'episodeid[]': '2'}),
      for (final path in [
        'episodes/wanted',
        'movies/wanted',
        'episodes/history',
        'movies/history',
        'episodes/blacklist',
      ])
        _send(HttpMethod.get, path, query: {'start': '0', 'length': '50'}),
      _send(HttpMethod.get, 'movies/blacklist'),
      _send(HttpMethod.get, 'providers'),
      _send(HttpMethod.get, 'history/stats', query: {'timeFrame': 'week'}),
      _send(HttpMethod.get, 'history/stats', query: {'timeFrame': 'month'}),
      _send(HttpMethod.get, 'system/languages/profiles'),
      _send(HttpMethod.get, 'system/languages'),
      _send(HttpMethod.get, 'providers/episodes', query: {'episodeid': '2'}),
      _send(HttpMethod.get, 'providers/movies', query: _movie),
      for (final (path, ids) in [
        ('episodes', _episode),
        ('movies', _movie),
      ]) ...[
        _send(HttpMethod.patch, '$path/subtitles', query: ids, form: _language),
        _send(HttpMethod.delete, '$path/subtitles', query: ids, form: _file),
        _send(HttpMethod.post, 'providers/$path', query: ids, form: _candidate),
        _send(
          HttpMethod.post,
          '$path/blacklist',
          query: ids,
          form: _blacklisted,
        ),
        _send(HttpMethod.delete, '$path/blacklist', form: _entry),
      ],
      _send(
        HttpMethod.patch,
        'subtitles',
        query: {'action': 'sync'},
        form: _sync,
      ),
    ];
    for (final request in listed) {
      expect(allowList.permits(request), isTrue, reason: request.path);
    }
  });

  test('refuses what is not listed', () {
    final unlisted = [
      _send(HttpMethod.get, 'history/stats'),
      _send(HttpMethod.get, 'history/stats', query: {'timeFrame': 'year'}),
      _send(HttpMethod.get, 'history/stats', query: {'timeFrame': 'trimester'}),
      for (final extra in ['action', 'provider', 'language'])
        _send(
          HttpMethod.get,
          'history/stats',
          query: {'timeFrame': 'week', extra: 'All'},
        ),
      for (final method in [
        HttpMethod.post,
        HttpMethod.patch,
        HttpMethod.put,
        HttpMethod.delete,
      ])
        _send(method, 'history/stats', query: {'timeFrame': 'week'}, form: {}),
      _send(HttpMethod.get, 'system/settings'),
      _send(HttpMethod.post, 'system/settings', form: {}),
      _send(HttpMethod.get, 'system/languages', query: {'history': 'true'}),
      _send(HttpMethod.post, 'system/languages', form: {}),
      _send(
        HttpMethod.get,
        'system/languages/profiles',
        query: {'profileid': '1'},
      ),
      _send(HttpMethod.post, 'system/languages/profiles', form: {}),
      _send(
        HttpMethod.post,
        'system/languages/profiles',
        form: {'name': 'New profile'},
      ),
      _send(HttpMethod.patch, 'system/languages/profiles', form: {}),
      _send(HttpMethod.delete, 'system/languages/profiles'),
      _send(HttpMethod.put, 'system/languages/profiles', form: {}),
      _send(HttpMethod.post, 'system/tasks', form: {'taskid': 'backup'}),
      _send(HttpMethod.post, 'system/tasks', query: {'taskid': 'backup'}),
      _send(HttpMethod.put, 'system/tasks', form: {'taskid': 'backup'}),
      _send(HttpMethod.patch, 'system/tasks', form: {'taskid': 'backup'}),
      _send(HttpMethod.delete, 'system/tasks', query: {'taskid': 'backup'}),
      _send(HttpMethod.get, 'system/tasks', query: {'taskid': 'backup'}),
      _send(HttpMethod.post, 'system/jobs', form: {'id': '1', 'action': 'x'}),
      _send(
        HttpMethod.post,
        'system/jobs',
        query: {'id': '1', 'action': 'force_start'},
      ),
      _send(HttpMethod.patch, 'system/jobs', form: {'queueName': 'pending'}),
      _send(HttpMethod.patch, 'system/jobs', query: {'queueName': 'failed'}),
      _send(HttpMethod.delete, 'system/jobs', query: {'id': '1'}),
      _send(HttpMethod.get, 'system/jobs', query: {'status': 'failed'}),
      _send(HttpMethod.get, 'system/jobs', query: {'id': '1'}),
      _send(HttpMethod.delete, 'system/logs'),
      _send(HttpMethod.patch, 'system/logs'),
      _send(HttpMethod.post, 'system/logs', form: {}),
      _send(HttpMethod.get, 'system/logs', query: {'level': 'error'}),
      _send(HttpMethod.post, 'system/releases', form: {}),
      _send(HttpMethod.delete, 'system/releases'),
      _send(HttpMethod.post, 'system/health', form: {}),
      _send(HttpMethod.post, 'system/status', form: {}),
      _send(HttpMethod.get, 'system/backups'),
      _send(HttpMethod.post, 'system/backups', form: {}),
      _send(HttpMethod.delete, 'system/backups', query: {'filename': 'x'}),
      _send(HttpMethod.patch, 'system/backups', query: {'filename': 'x'}),
      _send(HttpMethod.post, 'system/restart'),
      _send(HttpMethod.post, 'system/shutdown'),
      _send(HttpMethod.get, 'system/ping'),
      _send(HttpMethod.post, 'system', query: {'action': 'restart'}),
      for (final path in ['series', 'movies']) ...[
        _send(HttpMethod.post, path, form: {'profileid': '1'}),
        _send(HttpMethod.patch, path, form: {'action': 'search-wanted'}),
      ],
      for (final path in ['episodes', 'movies']) ...[
        _send(HttpMethod.post, '$path/subtitles', form: _language),
        _send(HttpMethod.post, '$path/blacklist', form: {}),
        _send(HttpMethod.delete, '$path/blacklist', form: {}),
        _send(HttpMethod.delete, '$path/blacklist'),
        _send(HttpMethod.delete, '$path/blacklist', form: {'all': 'true'}),
        _send(HttpMethod.delete, '$path/blacklist', form: {'all': 'True'}),
        _send(
          HttpMethod.delete,
          '$path/blacklist',
          form: {..._entry, 'all': 'true'},
        ),
        _send(
          HttpMethod.delete,
          '$path/blacklist',
          form: {..._entry, 'all': ''},
        ),
        _send(
          HttpMethod.delete,
          '$path/blacklist',
          query: {'all': 'true'},
          form: _entry,
        ),
        _send(
          HttpMethod.delete,
          '$path/blacklist',
          query: _entry,
          form: _entry,
        ),
        _send(HttpMethod.delete, '$path/blacklist', form: {'provider': 'p'}),
        _send(HttpMethod.delete, '$path/blacklist', form: {'subs_id': 's'}),
        _send(
          HttpMethod.delete,
          '$path/blacklist',
          form: {'provider': 'p', 'subs_id': ''},
        ),
        _send(
          HttpMethod.delete,
          '$path/blacklist',
          form: {'provider': '', 'subs_id': 's'},
        ),
        _send(
          HttpMethod.delete,
          '$path/blacklist',
          form: {..._entry, 'subtitles_path': '/a.srt'},
        ),
        _send(HttpMethod.post, '$path/blacklist', form: _blacklisted),
        _send(
          HttpMethod.post,
          '$path/blacklist',
          query: path == 'movies' ? _episode : _movie,
          form: _blacklisted,
        ),
        _send(
          HttpMethod.post,
          '$path/blacklist',
          query: path == 'movies' ? _movie : _episode,
          form: {..._blacklisted, 'forced': 'True'},
        ),
        _send(
          HttpMethod.post,
          '$path/blacklist',
          query: path == 'movies' ? _movie : _episode,
          form: {..._blacklisted, 'all': 'true'},
        ),
        for (final missing in _blacklisted.keys)
          _send(
            HttpMethod.post,
            '$path/blacklist',
            query: path == 'movies' ? _movie : _episode,
            form: {..._blacklisted}..remove(missing),
          ),
        for (final empty in _blacklisted.keys)
          _send(
            HttpMethod.post,
            '$path/blacklist',
            query: path == 'movies' ? _movie : _episode,
            form: {..._blacklisted, empty: ' '},
          ),
        _send(
          HttpMethod.post,
          '$path/blacklist',
          query: {...(path == 'movies' ? _movie : _episode), 'all': 'true'},
          form: _blacklisted,
        ),
        _send(
          HttpMethod.put,
          '$path/blacklist',
          query: path == 'movies' ? _movie : _episode,
          form: _blacklisted,
        ),
        _send(
          HttpMethod.patch,
          '$path/blacklist',
          query: path == 'movies' ? _movie : _episode,
          form: _blacklisted,
        ),
      ],
      _send(
        HttpMethod.get,
        'movies/blacklist',
        query: {'start': '0', 'length': '50'},
      ),
      _send(HttpMethod.get, 'episodes/blacklist', query: {'all': 'True'}),
      _send(HttpMethod.get, 'movies/blacklist', query: {'subs_id': 'x'}),
      _send(HttpMethod.put, 'movies/blacklist', form: {}),
      _send(HttpMethod.patch, 'episodes/blacklist', form: {}),
      _send(HttpMethod.delete, 'episodes/blacklist', query: {'all': 'true'}),
      _send(
        HttpMethod.delete,
        'movies/blacklist',
        query: {'provider': 'p', 'subs_id': 's'},
      ),
      _send(
        HttpMethod.post,
        'movies/blacklist',
        query: _movie,
        form: {'provider': 'p', 'subs_id': 's', 'language': 'en'},
      ),
      _send(
        HttpMethod.post,
        'episodes/blacklist',
        query: {'seriesid': '1'},
        form: _blacklisted,
      ),
      _send(
        HttpMethod.post,
        'episodes/blacklist',
        query: {'episodeid': '2'},
        form: _blacklisted,
      ),
      _send(HttpMethod.post, 'providers', form: {'action': 'reset'}),
      _send(HttpMethod.post, 'providers', query: {'action': 'reset'}),
      _send(HttpMethod.get, 'providers', query: {'history': 'true'}),
      _send(HttpMethod.get, 'providers', query: {'action': 'reset'}),
      _send(HttpMethod.patch, 'providers', form: {'action': 'reset'}),
      _send(HttpMethod.delete, 'providers'),
      for (final action in ['translate', 'extract', 'remove_HI'])
        _send(
          HttpMethod.patch,
          'subtitles',
          query: {'action': action},
          form: _sync,
        ),
      _send(HttpMethod.patch, 'subtitles', form: _sync),
      _send(
        HttpMethod.patch,
        'subtitles',
        query: {'action': 'sync'},
        form: {..._sync, 'action': 'translate'},
      ),
      _send(HttpMethod.delete, 'movies/subtitles', form: _file),
      _send(
        HttpMethod.delete,
        'episodes/subtitles',
        query: {'seriesid': '1'},
        form: _file,
      ),
      _send(HttpMethod.delete, 'movies/subtitles', query: _movie),
      _send(
        HttpMethod.delete,
        'movies/subtitles',
        query: _movie,
        form: {..._file, 'path': ''},
      ),
      _send(
        HttpMethod.delete,
        'movies/subtitles',
        query: {..._movie, ..._file},
      ),
      _send(HttpMethod.get, 'system/status', query: {'apikey': 'k'}),
    ];
    for (final request in unlisted) {
      expect(
        allowList.permits(request),
        isFalse,
        reason: '${request.method.name} ${request.path} ${request.query}',
      );
    }
  });
}

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _secret = 'SECRETsubsid0123456789';

Future<List<SubtitleHistoryEvent>> _history(
  Harness harness,
  SubtitleMediaType type,
) async => (await succeed(harness.subtitles.history(type))).items;

SubtitleHistoryEvent _blacklistable(
  List<SubtitleHistoryEvent> events,
  SubtitleAction kind,
) => events.firstWhere(
  (event) => event.kind == kind && event.blacklistSource?.subsId != null,
);

SubtitleHistoryEvent _event({
  SubtitleMedia? media,
  SubtitleAction kind = SubtitleAction.downloaded,
  SubtitleLanguage language = const SubtitleLanguage(code: 'en'),
  String? provider = 'p',
  bool blacklisted = false,
  SubtitleBlacklistSource? source = const SubtitleBlacklistSource(
    path: '/a.en.srt',
    subsId: 's',
  ),
}) => SubtitleHistoryEvent(
  whenText: '',
  mediaRef: media ?? SubtitleMedia.movie(1),
  title: 'A',
  language: language,
  action: '',
  provider: provider,
  kind: kind,
  blacklisted: blacklisted,
  blacklistSource: source,
);

SubtitleBlacklistEntry _entry({
  SubtitleMedia? media,
  String? provider = 'p',
  String? subsId = 's',
}) => SubtitleBlacklistEntry(
  whenText: '',
  mediaRef: media ?? SubtitleMedia.movie(1),
  title: 'A',
  language: const SubtitleLanguage(code: 'en'),
  provider: provider,
  subsId: subsId,
);

void main() {
  group('adding to the blacklist', () {
    test('sends one episode write with exactly the five values', () async {
      final harness = Harness();
      harness.server.routes['POST episodes/blacklist'] = textAnswer(
        recorded('blacklist_added'),
      );
      final event = _blacklistable(
        await _history(harness, SubtitleMediaType.episode),
        SubtitleAction.manuallyDownloaded,
      );
      harness.server.requests.clear();

      await accepted(harness.subtitles.addToBlacklist(event));

      final request = harness.server.requests.single;
      expect(asked(request), 'POST episodes/blacklist');
      expect(queryOf(request), {
        'seriesid': '${event.mediaRef.seriesId}',
        'episodeid': '${event.mediaRef.episodeId}',
      });
      final wire = records('episodes_history')
          .firstWhere((record) => record['subs_id'] == '/redacted/86');
      expect(formOf(request), {
        'provider': wire['provider'],
        'subs_id': wire['subs_id'],
        'language': 'fr',
        'subtitles_path': wire['subtitles_path'],
      });
    });

    test('sends one movie write with exactly the five values', () async {
      final harness = Harness();
      harness.server.routes['POST movies/blacklist'] = textAnswer(
        recorded('blacklist_added'),
      );
      final event = _blacklistable(
        await _history(harness, SubtitleMediaType.movie),
        SubtitleAction.manuallyDownloaded,
      );
      harness.server.requests.clear();

      await accepted(harness.subtitles.addToBlacklist(event));

      final request = harness.server.requests.single;
      expect(asked(request), 'POST movies/blacklist');
      expect(queryOf(request), {'radarrid': '${event.mediaRef.radarrId}'});
      expect(formOf(request).keys, [
        'provider',
        'subs_id',
        'language',
        'subtitles_path',
      ]);
      expect(formOf(request)['subs_id'], '/redacted/100');
      expect(formOf(request)['language'], 'en');
    });

    test('takes an answer with no body as accepted', () async {
      final harness = Harness();
      harness.server.routes['POST movies/blacklist'] = noContent();

      await accepted(harness.subtitles.addToBlacklist(_event()));
    });

    test('sends the language code and never its flags', () async {
      final harness = Harness();
      harness.server.routes['POST movies/blacklist'] = noContent();

      await accepted(
        harness.subtitles.addToBlacklist(
          _event(
            language: const SubtitleLanguage(
              code: 'de',
              forced: true,
              hi: true,
            ),
          ),
        ),
      );

      expect(formOf(harness.server.requests.single)['language'], 'de');
      expect(formOf(harness.server.requests.single).keys, hasLength(4));
    });

    test('is a server failure when the file is gone, sent once', () async {
      const failure = ServerError(statusCode: 500);
      final harness = Harness();
      harness.server.routes['POST movies/blacklist'] = failedAnswer(
        failure,
        status: 500,
        body: recorded('blacklist_add_failed'),
      );

      expect(
        await failureOf(harness.subtitles.addToBlacklist(_event())),
        same(failure),
      );
      expect(harness.server.requests, hasLength(1));
    });

    for (final failure in <ServiceFailure>[
      const NotFound(),
      const Conflict(),
      const OutcomeUnknown(),
      const Unreachable(),
      const Forbidden(),
      const AuthFailed(),
    ]) {
      test('passes on ${failure.runtimeType}, once', () async {
        final harness = Harness()..server.down = failedAnswer(failure);

        expect(
          await failureOf(harness.subtitles.addToBlacklist(_event())),
          same(failure),
        );
        expect(harness.server.requests, hasLength(1));
      });
    }

    test('says a web page is a proxy', () async {
      final harness = Harness();
      harness.server.routes['POST movies/blacklist'] = textAnswer(
        '<html></html>',
      );

      expect(
        await failureOf(harness.subtitles.addToBlacklist(_event())),
        isA<ProxyInterception>(),
      );
    });

    test('does not take an answer with content as accepted', () async {
      final harness = Harness();
      harness.server.routes['POST movies/blacklist'] = textAnswer('"done"');

      expect(
        await failureOf(harness.subtitles.addToBlacklist(_event())),
        isA<MalformedResponse>(),
      );
    });

    final refused = <String, SubtitleHistoryEvent>{
      'no source': _event(source: null),
      'no id of the subtitle': _event(
        source: const SubtitleBlacklistSource(path: '/a.srt'),
      ),
      'no provider': _event(provider: null),
      'an empty language': _event(language: const SubtitleLanguage(code: '')),
      'one already blacklisted': _event(blacklisted: true),
      'a deletion': _event(kind: SubtitleAction.deleted),
      'a synchronization': _event(kind: SubtitleAction.synchronized),
      'an upload': _event(kind: SubtitleAction.uploaded),
      'a translation': _event(kind: SubtitleAction.translated),
      'an unknown action': _event(kind: SubtitleAction.other),
      'a series': _event(media: SubtitleMedia.series(1)),
    };
    for (final MapEntry(key: label, value: event) in refused.entries) {
      test('sends nothing for $label', () async {
        final harness = Harness();

        expect(
          await failureOf(harness.subtitles.addToBlacklist(event)),
          isA<Validation>(),
        );
        expect(harness.server.requests, isEmpty);
      });
    }

    for (final kind in [
      SubtitleAction.downloaded,
      SubtitleAction.manuallyDownloaded,
      SubtitleAction.upgraded,
    ]) {
      test('is sent for ${kind.name}', () async {
        final harness = Harness();
        harness.server.routes['POST movies/blacklist'] = noContent();

        await accepted(harness.subtitles.addToBlacklist(_event(kind: kind)));

        expect(harness.server.requests, hasLength(1));
      });
    }

    test('reads the hidden source only for a path, not an id', () async {
      final harness = Harness();

      final events = await _history(harness, SubtitleMediaType.episode);

      for (final (index, record) in records('episodes_history').indexed) {
        final source = events[index].blacklistSource;
        expect(source?.path, record['subtitles_path']);
        expect(source?.subsId, record['subs_id']);
      }
    });

    test('keeps the secrets out of every description', () async {
      final harness = Harness();
      harness.server.routes['GET episodes/history'] = jsonAnswer({
        'data': [
          for (final record in records('episodes_history'))
            {
              ...record,
              'subs_id': _secret,
              'subtitles_path': '/media/$_secret.srt',
              'password': _secret,
            },
        ],
        'total': 11,
      });

      final events = await _history(harness, SubtitleMediaType.episode);

      for (final event in events) {
        expect('${event.blacklistSource}', isNot(contains(_secret)));
        expect('${event.blacklistSource}', isNot(contains('/media/')));
        expect('$event', isNot(contains(_secret)));
        expect(
          '${event.title}${event.action}${event.provider}${event.whenText}'
          '${event.score}${tag(event.language)}',
          isNot(contains(_secret)),
        );
      }
      final sent = harness.server.requests.map(
        (request) => '${request.path}${request.query}${request.headers}',
      );
      expect(sent.join(), isNot(contains(_secret)));
    });
  });

  group('removing from the blacklist', () {
    for (final (type, name) in [
      (SubtitleMediaType.movie, 'movies'),
      (SubtitleMediaType.episode, 'episodes'),
    ]) {
      test('sends one $name write with the provider and id only', () async {
        final harness = Harness();
        harness.server.routes['DELETE $name/blacklist'] =
            type == SubtitleMediaType.movie
            ? textAnswer(recorded('blacklist_removed'))
            : noContent();
        final entry = (await succeed(harness.subtitles.blacklist(type)))
            .items
            .first;
        harness.server.requests.clear();

        await accepted(harness.subtitles.removeFromBlacklist(entry));

        final request = harness.server.requests.single;
        expect(asked(request), 'DELETE $name/blacklist');
        expect(request.query, isEmpty);
        final wire = records('${name}_blacklist').first;
        expect(formOf(request), {
          'provider': wire['provider'],
          'subs_id': wire['subs_id'],
        });
      });
    }

    test('never sends all, in any form', () async {
      final harness = Harness();
      harness.server.routes['DELETE movies/blacklist'] = noContent();
      harness.server.routes['DELETE episodes/blacklist'] = noContent();

      await accepted(harness.subtitles.removeFromBlacklist(_entry()));
      await accepted(
        harness.subtitles.removeFromBlacklist(
          _entry(media: SubtitleMedia.series(1)),
        ),
      );

      for (final request in harness.server.requests) {
        expect(request.query, isEmpty);
        expect(formOf(request).keys, ['provider', 'subs_id']);
        expect('${request.query}${formOf(request)}', isNot(contains('all')));
      }
    });

    final refused = <String, SubtitleBlacklistEntry>{
      'no id': _entry(subsId: null),
      'no provider': _entry(provider: null),
    };
    for (final MapEntry(key: label, value: entry) in refused.entries) {
      test('sends nothing for an entry with $label', () async {
        final harness = Harness();

        expect(
          await failureOf(harness.subtitles.removeFromBlacklist(entry)),
          isA<Validation>(),
        );
        expect(harness.server.requests, isEmpty);
      });
    }

    for (final failure in <ServiceFailure>[
      const ServerError(statusCode: 500),
      const NotFound(),
      const OutcomeUnknown(),
      const Unreachable(),
      const Forbidden(),
    ]) {
      test('passes on ${failure.runtimeType}, once', () async {
        final harness = Harness()..server.down = failedAnswer(failure);

        expect(
          await failureOf(harness.subtitles.removeFromBlacklist(_entry())),
          same(failure),
        );
        expect(harness.server.requests, hasLength(1));
      });
    }

    test('reads the id of an entry and keeps it out of descriptions', () async {
      final harness = Harness();
      harness.server.routes['GET movies/blacklist'] = jsonAnswer({
        'data': [
          for (final record in records('movies_blacklist'))
            {...record, 'subs_id': _secret},
        ],
      });

      final entry = (await succeed(
        harness.subtitles.blacklist(SubtitleMediaType.movie),
      )).items.first;

      expect(entry.subsId, _secret);
      expect('$entry', isNot(contains(_secret)));
    });
  });
}

import 'dart:convert';

import 'package:bazarr/bazarr_module.dart';
import 'package:bazarr/src/api/bazarr_api.dart';
import 'package:bazarr/src/screens/bazarr_source.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

class _Logger implements Logger {
  @override
  void log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {}
}

BazarrSource _source(Harness harness) => BazarrSource(
  instanceId: instanceId,
  provider: harness.subtitles,
  api: BazarrApi(harness.context.http),
  logger: _Logger(),
  cache: harness.cache,
);

const _refusals = {
  'blacklist_add_failed': 'Subtitles file not found or permission issue.',
  'delete_failed': 'Subtitles file not found or permission issue.',
  'sync_failed': 'Subtitles file not found. Path mapping issue?',
  'not_found': 'Episode not found',
};

void main() {
  group('the wording of a refusal, recorded on both versions', () {
    for (final version in versions) {
      for (final MapEntry(key: name, value: text) in _refusals.entries) {
        test('$name on $version is Bazarr\'s own text', () {
          expect(jsonDecode(recorded(name, version)), text);
        });
      }
    }

    test('1.5.0 answers 404 to a search of a movie it does not hold', () {
      expect(
        jsonDecode(recorded('search_unknown_movie', '1.5.0')),
        'Movie not found',
      );
    });
  });

  group('the answers of Bazarr 1.5.0', () {
    test('providers: the one that cannot be reached is throttled', () async {
      final harness = Harness('1.5.0');
      harness.server.routes['GET providers'] = jsonAnswer(
        fixture('providers', '1.5.0'),
      );

      final statuses = await succeed(_source(harness).providerStatuses());

      expect(
        [
          for (final s in statuses)
            '${s.name}|${s.health.name}|${s.reason}|${s.retry}',
        ],
        [
          'podnapisi|throttled|ConnectionError|in 9 minutes',
          'embeddedsubtitles|good|null|null',
        ],
      );
    });

    test(
      'language profiles: two, the second with a hearing-impaired one',
      () async {
        final harness = Harness('1.5.0');
        harness.server.routes['GET system/languages/profiles'] = textAnswer(
          recorded('profiles', '1.5.0'),
        );

        final profiles = await succeed(_source(harness).languageProfiles());

        expect(profiles.map((p) => p.id).toList(), [1, 2]);
        expect(profiles.last.languages.map((l) => tag(l.language)).toList(), [
          'fr',
          'en:hi',
        ]);
      },
    );

    test('the blacklist of episodes: one entry with provider and id', () async {
      final harness = Harness('1.5.0');
      harness.server.routes['GET episodes/blacklist'] = jsonAnswer(
        fixture('episodes_blacklist', '1.5.0'),
      );

      final page = await succeed(
        harness.subtitles.blacklist(SubtitleMediaType.episode),
      );

      expect(page.items, hasLength(1));
      expect(page.items.single.provider, isNotNull);
      expect(page.items.single.subsId, isNotNull);
      expect(page.items.single.language.code, 'en');
    });

    test('the blacklist of movies is an empty list', () async {
      final harness = Harness('1.5.0');
      harness.server.routes['GET movies/blacklist'] = jsonAnswer(
        fixture('movies_blacklist', '1.5.0'),
      );

      final page = await succeed(
        harness.subtitles.blacklist(SubtitleMediaType.movie),
      );

      expect(page.items, isEmpty);
    });

    test('health: nothing to report', () async {
      final harness = Harness('1.5.0');
      harness.server.routes['GET system/health'] = jsonAnswer(
        fixture('system_health', '1.5.0'),
      );
      final health = BazarrModule().capability<HealthProvider>(
        harness.context,
      )!;

      expect(await succeed(health.health()), isEmpty);
    });
  });

  group('history actions seen on real servers', () {
    for (final version in versions) {
      test('$version holds an upload and reads it as one', () async {
        final harness = Harness(version);
        harness.server.routes['GET episodes/history'] = jsonAnswer(
          fixture('episodes_history_actions', version),
        );

        final page = await succeed(
          harness.subtitles.history(SubtitleMediaType.episode),
        );

        final kinds = page.items.map((e) => e.kind).toSet();
        expect(kinds, contains(SubtitleAction.uploaded));
        expect(kinds, contains(SubtitleAction.deleted));
        expect(kinds, contains(SubtitleAction.synchronized));
        expect(kinds, isNot(contains(SubtitleAction.other)));
      });
    }
  });
}

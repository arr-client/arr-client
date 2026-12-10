import 'package:bazarr/bazarr_module.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Harness _harness() {
  final harness = Harness();
  harness.server.routes['GET system/health'] = jsonAnswer(
    fixture('system_health'),
  );
  return harness;
}

HealthProvider _health(Harness harness) =>
    BazarrModule().capability<HealthProvider>(harness.context) ??
    (throw TestFailure('Bazarr has no HealthProvider'));

SubtitleOverview _overview(Harness harness) =>
    harness.subtitles as SubtitleOverview;

void main() {
  group('health', () {
    test('is offered, without disk space', () {
      final module = BazarrModule();
      final probe = ProbeResult(
        product: 'Bazarr',
        version: latest,
        newerThanTested: false,
      );

      expect(
        module.capabilitiesFor(probe, null),
        containsAll([CapabilityKind.subtitle, CapabilityKind.health]),
      );
      expect(_health(_harness()).providesDiskSpace, isFalse);
    });

    test('reads the problems Bazarr reports, as plain text', () async {
      final harness = _harness();

      final issues = await succeed(_health(harness).health());

      final wire = records('system_health');
      expect(issues, hasLength(wire.length));
      expect(issues.single.source, wire.single['object']);
      expect(issues.single.message, wire.single['issue']);
      expect(issues.single.level, HealthLevel.warning);
      expect(issues.single.helpUrl, isNull);
      expect(harness.server.sent, ['GET system/health']);
    });

    test('tidies what Bazarr says: no path, key, address or control', () async {
      final harness = _harness();
      const key = '0123456789abcdef0123456789abcdef';
      harness.server.routes['GET system/health'] = jsonAnswer({
        'data': [
          {
            'object': '/mnt/media/tv/Show (2020)/Season 1',
            'issue':
                'Cannot reach http://10.0.0.5:8989/api?apikey=$key and '
                '192.168.1.20:7878, see C:\\Users\\me\\bazarr\\db.sqlite and '
                '/config/db/bazarr.db\u0007\n${'x' * 400}',
          },
        ],
      });

      final issue = (await succeed(_health(harness).health())).single;

      expect(issue.source, '[redacted]');
      for (final secret in [
        key,
        '10.0.0.5',
        '192.168.1.20',
        '/config',
        'C:\\',
        'bazarr.db',
        '\u0007',
        '\n',
        'mnt',
      ]) {
        expect(issue.message, isNot(contains(secret)));
        expect(issue.source, isNot(contains(secret)));
      }
      expect(issue.message, contains('Cannot reach'));
      expect(issue.message.runes.length, lessThanOrEqualTo(301));
    });

    test('caps a long text', () async {
      final harness = _harness();
      harness.server.routes['GET system/health'] = jsonAnswer({
        'data': [
          {'object': 'Database', 'issue': 'word ' * 200},
        ],
      });

      final issue = (await succeed(_health(harness).health())).single;

      expect(issue.message.runes.length, lessThanOrEqualTo(301));
      expect(issue.message, endsWith('…'));
    });

    test('keeps a plain sentence as it is', () async {
      final harness = _harness();
      harness.server.routes['GET system/health'] = jsonAnswer({
        'data': [
          {
            'object': 'Missing languages profile',
            'issue': 'You must create at least one languages profile.',
          },
        ],
      });

      final issue = (await succeed(_health(harness).health())).single;

      expect(issue.source, 'Missing languages profile');
      expect(issue.message, 'You must create at least one languages profile.');
    });

    test('reads nothing for disk space', () async {
      final harness = _harness();

      expect(await succeed(_health(harness).diskSpace()), isEmpty);
      expect(harness.server.requests, isEmpty);
    });

    test('says nothing is wrong when Bazarr lists no problem', () async {
      final harness = _harness();
      harness.server.routes['GET system/health'] = jsonAnswer({
        'data': <Object?>[],
      });

      expect(await succeed(_health(harness).health()), isEmpty);
    });

    test('cannot understand a problem without its text', () async {
      final harness = _harness();
      harness.server.routes['GET system/health'] = jsonAnswer({
        'data': [
          {'object': 'x'},
        ],
      });

      expect(
        await failureOf(_health(harness).health()),
        isA<MalformedResponse>(),
      );
    });

    test('passes on a failure', () async {
      const failure = ServerError(statusCode: 500);
      final harness = _harness()..server.down = failedAnswer(failure);

      expect(await failureOf(_health(harness).health()), same(failure));
    });
  });

  group('summary', () {
    test(
      'counts what is wanted from the totals and reads the versions',
      () async {
        final harness = _harness();
        harness.server.routes['GET movies/wanted'] = jsonAnswer({
          ...fixture('movies_wanted'),
          'total': 41,
        });
        harness.server.routes['GET episodes/wanted'] = jsonAnswer({
          ...fixture('episodes_wanted'),
          'total': 7,
        });

        final summary = await succeed(_overview(harness).summary());

        final status =
            fixture('system_status')['data']! as Map<String, Object?>;
        expect(summary.wantedMovies, 41);
        expect(summary.wantedEpisodes, 7);
        expect(summary.companions?.seriesVersion, status['sonarr_version']);
        expect(summary.companions?.movieVersion, status['radarr_version']);
      },
    );

    test('asks for one row of each list and nothing else', () async {
      final harness = _harness();

      await succeed(_overview(harness).summary());

      expect(
        harness.server.sent,
        unorderedEquals([
          'GET movies/wanted',
          'GET episodes/wanted',
          'GET system/status',
        ]),
      );
      for (final request in harness.server.requests) {
        if (asked(request).endsWith('wanted')) {
          expect(queryOf(request), {'start': '0', 'length': '1'});
        }
      }
    });

    test('reads a server Bazarr cannot reach as not connected', () async {
      final harness = _harness();
      harness.server.routes['GET system/status'] = jsonAnswer(
        fixture('system_status_disconnected'),
      );

      final summary = await succeed(_overview(harness).summary());

      expect(summary.companions, isNotNull);
      expect(summary.companions?.seriesVersion, isNull);
      expect(summary.companions?.movieVersion, isNull);
    });

    test('reads unknown, in any case, as not connected', () async {
      for (final word in ['unknown', 'Unknown', ' UNKNOWN ']) {
        final harness = _harness();
        harness.server.routes['GET system/status'] = jsonAnswer({
          'data': {
            ...(fixture('system_status')['data']! as Map<String, Object?>),
            'sonarr_version': word,
            'radarr_version': word,
          },
        });

        final summary = await succeed(_overview(harness).summary());

        expect(summary.companions, isNotNull, reason: word);
        expect(summary.companions?.seriesVersion, isNull, reason: word);
        expect(summary.companions?.movieVersion, isNull, reason: word);
      }
    });

    test('leaves out the part that could not be read', () async {
      final harness = _harness();
      harness.server.routes['GET movies/wanted'] = failedAnswer(
        const ServerError(statusCode: 500),
      );
      harness.server.routes['GET system/status'] = jsonAnswer({'data': 3});

      final summary = await succeed(_overview(harness).summary());

      expect(summary.wantedMovies, isNull);
      expect(summary.wantedEpisodes, isNotNull);
      expect(summary.companions, isNull);
    });

    test('fails when nothing could be read', () async {
      const failure = Unreachable();
      final harness = _harness()..server.down = failedAnswer(failure);

      expect(await failureOf(_overview(harness).summary()), same(failure));
    });

    test('is the same for every supported version', () async {
      for (final version in versions) {
        final harness = Harness(version);

        final summary = await succeed(_overview(harness).summary());

        expect(
          summary.wantedMovies,
          (fixture('movies_wanted', version)['total']! as int),
        );
      }
    });
  });

  group('routes', () {
    test('open the tabs and the providers', () {
      final overview = _overview(_harness());

      expect(
        overview.tabRoute(SubtitleEntryTab.history).location,
        '/instances/$instanceId/bazarr/subtitles?tab=history',
      );
      expect(
        overview.tabRoute(SubtitleEntryTab.browse).location,
        '/instances/$instanceId/bazarr/subtitles?tab=browse',
      );
      expect(
        overview.providersRoute().location,
        '/instances/$instanceId/bazarr/subtitles/providers',
      );
    });
  });
}

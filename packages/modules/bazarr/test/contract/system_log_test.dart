import 'package:bazarr/bazarr_module.dart';
import 'package:bazarr/src/api/bazarr_api.dart';
import 'package:bazarr/src/models/system_records.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

class _Run {
  _Run() : harness = Harness() {
    final base = harness.context;
    memory =
        BazarrModule().capability<HealthProvider>(
              InstanceContext(
                instance: base.instance,
                http: base.http,
                artwork: base.artwork,
                navigator: base.navigator,
                cache: harness.cache,
                logger: base.logger,
              ),
            )!
            as SystemReports;
  }

  final Harness harness;
  late final SystemReports memory;

  FakeBazarr get server => harness.server;

  int get downloads => server.sent.where((r) => r == 'GET system/logs').length;
}

String _two(int n) => '$n'.padLeft(2, '0');

Map<String, Object?> _line(
  String message, {
  String type = 'INFO',
  int at = 0,
}) => {
  'timestamp': '2026-12-10 07:${_two(at ~/ 60 % 60)}:${_two(at % 60)}',
  'type': type,
  'message': message,
  'exception': null,
};

Result<ServiceResponse, HttpError> _log(List<Map<String, Object?>> lines) =>
    jsonAnswer({'data': lines});

void main() {
  test('the kept log holds only redacted text', () {
    final log = readLogSnapshot({
      'data': [
        {
          ..._line('login password=hunter2 at 10.0.0.5 by jo@example.org'),
          'exception': 'Trace /data/tv/secret/file.py host.lan:6767',
        },
      ],
    });

    final kept = '${log.entries.map((e) => '${e.message} ${e.exception}')}';

    for (final secret in [
      'hunter2',
      '10.0.0.5',
      'example.org',
      'secret/file',
      'host.lan',
    ]) {
      expect(kept, isNot(contains(secret)));
    }
  });

  group('the log is read once and paged here', () {
    test(
      'a page after the first, and another filter, do not read again',
      () async {
        final run = _Run();
        run.server.routes['GET system/logs'] = _log([
          for (var i = 0; i < 120; i++) _line('line $i', at: 120 - i),
          _line('bad', type: 'ERROR', at: 200),
        ]);

        final first = await succeed(run.memory.events());
        final second = await succeed(run.memory.events(page: 2));
        final third = await succeed(run.memory.events(page: 3));
        final errors = await succeed(
          run.memory.events(atLeast: ServerLogLevel.error),
        );

        expect(run.downloads, 1);
        expect(first.entries.map((e) => e.message).first, 'line 0');
        expect(second.entries, hasLength(50));
        expect(third.entries, hasLength(21));
        expect(errors.entries.single.message, 'bad');
        expect(
          {
            ...first.entries,
            ...second.entries,
            ...third.entries,
          }.map((e) => e.id),
          hasLength(121),
        );
      },
    );

    test('forgetting the log reads it again, and only then', () async {
      final run = _Run();
      run.server.routes['GET system/logs'] = _log([_line('a')]);
      await succeed(run.memory.events());
      await succeed(run.memory.events());
      expect(run.downloads, 1);

      (run.memory as EventsMemory).forgetEvents();
      run.server.routes['GET system/logs'] = _log([_line('b'), _line('a')]);
      final page = await succeed(run.memory.events());

      expect(run.downloads, 2);
      expect(page.entries.map((e) => e.message), ['b', 'a']);
    });

    test('a failed read is not remembered', () async {
      final run = _Run();
      run.server.routes['GET system/logs'] = failedAnswer(const Unreachable());
      expect(await failureOf(run.memory.events()), isA<Unreachable>());

      run.server.routes['GET system/logs'] = _log([_line('a')]);

      expect(await succeed(run.memory.events()), isNotNull);
      expect(run.downloads, 2);
    });

    test(
      'an entry keeps its id when a newer line is added and it is read again',
      () async {
        final run = _Run();
        final lines = [for (var i = 0; i < 5; i++) _line('m$i', at: 10 - i)];
        run.server.routes['GET system/logs'] = _log(lines);
        final before = (await succeed(run.memory.events())).entries;

        (run.memory as EventsMemory).forgetEvents();
        run.server.routes['GET system/logs'] = _log([
          _line('new', at: 30),
          ...lines,
        ]);
        final after = (await succeed(run.memory.events())).entries;

        expect(after.first.message, 'new');
        expect(after.skip(1).map((e) => e.id), before.map((e) => e.id));
      },
    );

    test('identical lines get different ids, the same each time', () async {
      final run = _Run();
      run.server.routes['GET system/logs'] = _log([
        for (var i = 0; i < 4; i++) _line('same'),
      ]);

      final one = (await succeed(run.memory.events())).entries;
      (run.memory as EventsMemory).forgetEvents();
      final two = (await succeed(run.memory.events())).entries;

      expect(one.map((e) => e.id).toSet(), hasLength(4));
      expect(two.map((e) => e.id), one.map((e) => e.id));
    });

    test(
      'only the newest two thousand are kept, and the page says so',
      () async {
        final run = _Run();
        run.server.routes['GET system/logs'] = _log([
          for (var i = 0; i < 2300; i++) _line('line $i', at: i),
        ]);

        final all = await succeed(run.memory.events(pageSize: 5000));
        final none = await succeed(run.memory.events(page: 2, pageSize: 5000));

        expect(all.entries, hasLength(2000));
        expect(all.total, 2000);
        expect(all.limit, 2000);
        expect(all.truncated, isTrue);
        expect(all.entries.last.message, 'line 1999');
        expect(none.entries, isEmpty);
      },
    );

    test('a log of two thousand or fewer is not called cut', () async {
      final run = _Run();
      run.server.routes['GET system/logs'] = _log([
        for (var i = 0; i < 2000; i++) _line('line $i'),
      ]);

      final page = await succeed(run.memory.events());

      expect(page.truncated, isFalse);
      expect(page.total, 2000);
    });

    test('is asked for with a bound on its size', () async {
      final run = _Run();
      run.server.routes['GET system/logs'] = _log([_line('a')]);

      await succeed(run.memory.events());

      expect(run.server.requests.single.maxBytes, logLimit);
      expect(logLimit, lessThan(ResponseLimit.api));
    });

    test(
      'a body over one mebibyte is read, cut and redacted all the same',
      () async {
        final run = _Run();
        run.server.routes['GET system/logs'] = _log([
          for (var i = 0; i < 2600; i++)
            _line('password=SECRET$i ${'text ' * 120}', at: i),
        ]);

        final page = await succeed(run.memory.events(pageSize: 3));

        expect(run.server.sent, ['GET system/logs']);
        expect(page.total, 2000);
        expect(page.entries.first.message, startsWith('password=[redacted]'));
        expect(
          '${page.entries.map((e) => e.message)}',
          isNot(contains('SECRET')),
        );
      },
    );

    test('a big body that is not JSON is a malformed answer', () async {
      final run = _Run();
      run.server.routes['GET system/logs'] = textAnswer('[${'1,' * 700000}');

      expect(await failureOf(run.memory.events()), isA<MalformedResponse>());
    });

    test(
      'an answer too large for the client is a failure, nothing kept',
      () async {
        final run = _Run();
        run.server.routes['GET system/logs'] = failedAnswer(
          const MalformedResponse(),
        );

        expect(await failureOf(run.memory.events()), isA<MalformedResponse>());
        run.server.routes['GET system/logs'] = _log([_line('a')]);
        expect(await succeed(run.memory.events()), isNotNull);
      },
    );
  });

  group('the installed version when Bazarr does not list it', () {
    Future<List<ServerUpdate>> read(
      String installed, {
      bool listed = false,
      List<String>? asked,
      List<String> names = const ['v1.6.2', 'v1.6.1'],
    }) async {
      final run = _Run();
      final base = (fixture('system_status')['data']! as Map<String, Object?>);
      run.server.routes['GET system/status'] = jsonAnswer({
        'data': {...base, 'bazarr_version': installed},
      });
      run.server.routes['GET system/releases'] = jsonAnswer({
        'data': [
          for (final (i, name) in names.indexed)
            {
              ...records('system_releases').first,
              'name': name,
              'current': listed && i == 0,
            },
        ],
      });
      final result = await succeed(run.memory.updates());
      asked?.addAll(run.server.sent);
      return result;
    }

    for (final (version, shown) in [
      ('1.6.3', UpdateAvailability.upToDate),
      ('1.7.0-dev', UpdateAvailability.upToDate),
      ('1.6.2.1', UpdateAvailability.upToDate),
      ('v1.6.2.0.1', UpdateAvailability.upToDate),
      ('1.6.2', UpdateAvailability.upToDate),
      ('1.6.2.0', UpdateAvailability.upToDate),
      ('1.6.1', UpdateAvailability.available),
      ('1.5.9.9', UpdateAvailability.available),
      ('1.6.1.9', UpdateAvailability.available),
      ('0.9', UpdateAvailability.available),
      ('1.10', UpdateAvailability.upToDate),
      ('1.6.2-dev', UpdateAvailability.unknown),
      ('1.6.2.0-beta1', UpdateAvailability.unknown),
      ('1.6.3-dev', UpdateAvailability.upToDate),
      ('1.6.1-dev', UpdateAvailability.available),
      ('99999999999999999999.1', UpdateAvailability.unknown),
      ('1.99999999999999999999', UpdateAvailability.unknown),
      ('dev', UpdateAvailability.unknown),
      ('', UpdateAvailability.unknown),
      ('nightly-2026', UpdateAvailability.unknown),
    ]) {
      test('$version reads as $shown', () async {
        final updates = await read(version);

        expect(updateAvailability(updates), shown);
        if (shown != UpdateAvailability.unknown) {
          expect(updates.where((u) => u.installed), hasLength(1));
        } else {
          expect(updates.any((u) => u.latest), isFalse);
          expect(updates.any((u) => u.installed), isFalse);
        }
      });
    }

    for (final (version, shown) in [
      ('1.6.2', UpdateAvailability.available),
      ('1.6.2.0.9', UpdateAvailability.available),
      ('1.6.2.1', UpdateAvailability.upToDate),
      ('1.6.2.2', UpdateAvailability.upToDate),
    ]) {
      test('$version against a four part release reads as $shown', () async {
        final updates = await read(version, names: ['v1.6.2.1']);

        expect(updateAvailability(updates), shown);
      });
    }

    test(
      'a version ahead of the list is shown first, installed, not latest',
      () async {
        final updates = await read('1.7.0-dev');

        expect(updates.first.version, '1.7.0-dev');
        expect(updates.first.installed, isTrue);
        expect(updates.first.latest, isFalse);
        expect(updates[1].version, 'v1.6.2');
        expect(updates[1].latest, isTrue);
      },
    );

    test(
      'a listed current release is trusted and status is not read',
      () async {
        final asked = <String>[];

        final updates = await read('9.9.9', listed: true, asked: asked);

        expect(asked, ['GET system/releases']);
        expect(updateAvailability(updates), UpdateAvailability.upToDate);
        expect(updates, hasLength(2));
      },
    );

    test('a status that fails says could not tell, not update', () async {
      final run = _Run();
      run.server.routes['GET system/releases'] = jsonAnswer({
        'data': [
          {...records('system_releases').first, 'current': false},
        ],
      });
      run.server.routes['GET system/status'] = failedAnswer(
        const Unreachable(),
      );

      final updates = await succeed(run.memory.updates());

      expect(updateAvailability(updates), UpdateAvailability.unknown);
    });

    test(
      'a release read that fails is the failure, status is not asked',
      () async {
        final run = _Run();
        run.server.routes['GET system/releases'] = failedAnswer(
          const Unreachable(),
        );

        expect(await failureOf(run.memory.updates()), isA<Unreachable>());
        expect(run.server.sent, ['GET system/releases']);
      },
    );
  });
}

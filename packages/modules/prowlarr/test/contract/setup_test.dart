import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prowlarr/src/models/setup_records.dart';

import 'support.dart';

void main() {
  group('the recordings', () {
    for (final name in ['applications', 'downloadclient']) {
      test('of $name hold no value of a setting', () {
        for (final record in records(fixture(name))) {
          for (final field in records(record['fields'])) {
            expect(
              field['value'],
              anyOf(isNull, isA<bool>(), 0, 'redacted', isA<List<Object?>>()),
              reason: '${field['name']}',
            );
            if (field['value'] case final List<Object?> list) {
              expect(list.every((item) => item == 0), isTrue);
            }
          }
        }
        final text = File('test/fixtures/3.1.0.5799/$name.json')
            .readAsStringSync();
        for (final address in RegExp(r'https?://[^"]+').allMatches(text)) {
          expect(address[0], contains('redacted.invalid'));
        }
      });
    }
  });

  group('applications', () {
    test('are read with one GET and nothing else', () async {
      final harness = Harness();

      await succeed(harness.setup.applications());

      expect(harness.server.sent, ['GET applications']);
      expect(harness.server.requests.single.query, isEmpty);
      expect(harness.server.requests.single.body, isNull);
    });

    test('carry the name, kind, sync level, whether on, and tags', () async {
      final wire = records(fixture('applications')).single;

      final found = await succeed(Harness().setup.applications());

      expect(found, hasLength(1));
      expect(found.single.id, wire['id']);
      expect(found.single.name, wire['name']);
      expect(found.single.kind, 'Sonarr');
      expect(found.single.syncLevel, SyncLevel.addOnly);
      expect(found.single.enabled, isTrue);
      expect(found.single.tagIds, [1]);
    });

    test('read every sync level and the kinds Prowlarr has', () async {
      final base = records(fixture('applications')).single;
      final wire = [
        for (final (index, level) in [
          'disabled',
          'addOnly',
          'fullSync',
          'sideways',
        ].indexed)
          {
            ...base,
            'id': index + 1,
            'syncLevel': level,
            'enable': index != 1,
            'implementationName': [
              'Sonarr',
              'Radarr',
              'Lidarr',
              'Readarr',
            ][index],
          },
      ];
      final harness = Harness()
        ..server.routes['GET applications'] = jsonAnswer(wire);

      final found = await succeed(harness.setup.applications());

      expect(found.map((application) => application.syncLevel), [
        SyncLevel.disabled,
        SyncLevel.addOnly,
        SyncLevel.fullSync,
        SyncLevel.unknown,
      ]);
      expect(found.map((application) => application.kind), [
        'Sonarr',
        'Radarr',
        'Lidarr',
        'Readarr',
      ]);
      expect(found.map((application) => application.enabled), [
        true,
        false,
        true,
        true,
      ]);
    });

    test(
      'fall back to the implementation where the kind has no name',
      () async {
        final wire = records(fixture('applications'))
          ..first.remove('implementationName');
        final harness = Harness()
          ..server.routes['GET applications'] = jsonAnswer(wire);

        expect(
          (await succeed(harness.setup.applications())).single.kind,
          'Sonarr',
        );
      },
    );

    test('cannot be understood without an id or a name', () async {
      for (final field in ['id', 'name']) {
        final wire = records(fixture('applications'))..first.remove(field);
        final harness = Harness()
          ..server.routes['GET applications'] = jsonAnswer(wire);

        expect(
          await failureOf(harness.setup.applications()),
          isA<MalformedResponse>(),
          reason: field,
        );
      }
    });

    test('cannot be understood from an answer that is no list', () async {
      final harness = Harness()
        ..server.routes['GET applications'] = jsonAnswer(<String, Object?>{});

      expect(
        await failureOf(harness.setup.applications()),
        isA<MalformedResponse>(),
      );
    });

    test('pass on the refusal of a key', () async {
      final harness = Harness()
        ..server.routes['GET applications'] = failedAnswer(
          const AuthFailed(),
          status: 401,
        );

      expect(await failureOf(harness.setup.applications()), isA<AuthFailed>());
    });
  });

  group('download clients', () {
    test('carry the name, protocol, whether on, and priority', () async {
      final wire = records(fixture('downloadclient'));

      final found = await succeed(Harness().setup.downloadClients());

      expect(found.map((client) => client.id), wire.map((r) => r['id']));
      expect(found.map((client) => client.name), wire.map((r) => r['name']));
      expect(found.map((client) => client.protocol), [
        DownloadProtocol.torrent,
        DownloadProtocol.usenet,
      ]);
      expect(found.map((client) => client.enabled), [false, true]);
      expect(found.map((client) => client.priority), [25, 5]);
    });

    test('read a protocol and a priority they do not know', () async {
      final wire = records(fixture('downloadclient'));
      wire[0]['protocol'] = 'carrierPigeon';
      wire[1].remove('priority');
      final harness = Harness()
        ..server.routes['GET downloadclient'] = jsonAnswer(wire);

      final found = await succeed(harness.setup.downloadClients());

      expect(found[0].protocol, DownloadProtocol.unknown);
      expect(found[1].priority, isNull);
    });

    test('cannot be understood without an id or a name', () async {
      for (final field in ['id', 'name']) {
        final wire = records(fixture('downloadclient'))..first.remove(field);
        final harness = Harness()
          ..server.routes['GET downloadclient'] = jsonAnswer(wire);

        expect(
          await failureOf(harness.setup.downloadClients()),
          isA<MalformedResponse>(),
          reason: field,
        );
      }
    });
  });

  group('tags', () {
    test('carry the label and what uses it', () async {
      final wire = records(fixture('tag_detail'));

      final found = await succeed(Harness().setup.tags());

      expect(found.map((tag) => tag.label), wire.map((r) => r['label']));
      expect(found[0].applicationIds, [1]);
      expect(found[0].unused, isFalse);
      expect(found[1].applicationIds, isEmpty);
      expect(found[1].unused, isTrue);
    });

    test('count indexers, proxies and notifications', () async {
      final wire = records(fixture('tag_detail'));
      wire[1]['indexerIds'] = [4, 5];
      wire[1]['indexerProxyIds'] = [1];
      wire[1]['notificationIds'] = [7, 8];
      final harness = Harness()
        ..server.routes['GET tag/detail'] = jsonAnswer(wire);

      final found = await succeed(harness.setup.tags());

      expect(found[1].indexerIds, [4, 5]);
      expect(found[1].otherUses, 3);
      expect(found[1].unused, isFalse);
      expect(harness.server.sent, ['GET tag/detail']);
    });

    test('cannot be understood without an id or a label', () async {
      for (final field in ['id', 'label']) {
        final wire = records(fixture('tag_detail'))..first.remove(field);
        final harness = Harness()
          ..server.routes['GET tag/detail'] = jsonAnswer(wire);

        expect(
          await failureOf(harness.setup.tags()),
          isA<MalformedResponse>(),
          reason: field,
        );
      }
    });
  });

  group('application problems', () {
    test('are none while health speaks of other things', () async {
      final found = await succeed(Harness().setup.applicationProblems());

      expect(found, isEmpty);
    });

    test('are the health items of the application checks only', () async {
      final base = records(fixture('health')).single;
      final harness = Harness()
        ..server.routes['GET health'] = jsonAnswer([
          base,
          {
            ...base,
            'source': 'ApplicationStatusCheck',
            'type': 'warning',
            'message': 'Applications unavailable due to failures: Alpha',
          },
          {
            ...base,
            'source': 'ApplicationLongTermStatusCheck',
            'type': 'error',
            'message': 'Applications unavailable for a long time: Beta',
          },
        ]);

      final found = await succeed(harness.setup.applicationProblems());

      expect(found.map((problem) => problem.isError), [false, true]);
      final applications = [
        for (final name in ['Alpha', 'Beta', 'Gamma'])
          SyncedApplication(
            id: 1,
            name: name,
            kind: 'Sonarr',
            syncLevel: SyncLevel.fullSync,
            enabled: true,
            tagIds: const [],
          ),
      ];
      expect(
        [
          for (final application in applications)
            found
                .where((problem) => problem.names(application, applications))
                .length,
        ],
        [1, 1, 0],
      );
    });

    group('name an application by whole names only', () {
      SyncedApplication app(String name) => SyncedApplication(
        id: 1,
        name: name,
        kind: 'Sonarr',
        syncLevel: SyncLevel.fullSync,
        enabled: true,
        tagIds: const [],
      );
      ApplicationProblem problem(String message) =>
          ApplicationProblem(message: message, isError: false);
      List<bool> named(String message, List<String> names) {
        final applications = [for (final name in names) app(name)];
        return [
          for (final one in applications)
            problem(message).names(one, applications),
        ];
      }

      const prefix = 'Applications unavailable due to failures: ';

      test('not by a prefix of a longer name', () {
        expect(named('${prefix}Sonarr 4K', ['Sonarr', 'Sonarr 4K']), [
          false,
          true,
        ]);
      });

      test('not by a short name inside other words', () {
        expect(named('${prefix}Radarr, Lidarr', ['R', 'Radarr', 'Lidarr']), [
          false,
          true,
          true,
        ]);
      });

      test('none where two applications share a name', () {
        expect(named('${prefix}Sonarr', ['Sonarr', 'Sonarr']), [false, false]);
      });

      test('none where a name holds a comma and space', () {
        expect(named('${prefix}A, B', ['A', 'B, C']), [false, false]);
      });

      test('none where the text is not in the shape', () {
        expect(
          named('All applications are unavailable due to failures', ['Sonarr']),
          [false],
        );
        expect(named('Sonarr is down', ['Sonarr']), [false]);
      });
    });
  });
}

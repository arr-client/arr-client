import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/radarr_module.dart';

import 'library_support.dart';
import 'manage_support.dart';

const _versions = ['5.6.0.8846', '7.0.3.10918'];

const _fixtures = {
  LibraryCommand.refreshAll: 'library_command_refresh_all',
  LibraryCommand.rssSync: 'library_command_rss_sync',
  LibraryCommand.searchMissing: 'library_command_missing_search',
};

const _bodies = <LibraryCommand, Map<String, Object?>>{
  LibraryCommand.refreshAll: {'name': 'RefreshMovie'},
  LibraryCommand.rssSync: {'name': 'RssSync'},
  LibraryCommand.searchMissing: {'name': 'MissingMoviesSearch'},
};

Object? _read(String version, String name) => jsonDecode(
  File('test/fixtures/versions/$version/$name.json').readAsStringSync(),
);

Map<String, Object?> _record(String version, String name) =>
    _read(version, name)! as Map<String, Object?>;

class _Server extends ManageRadarr {
  _Server(this.version);

  final String version;

  Result<ServiceResponse, HttpError>? writeAnswer;

  List<Object?>? running;

  Result<ServiceResponse, HttpError>? countAnswer;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    final path = request.path.substring('api/v3/'.length);
    if (request.method == HttpMethod.post) {
      if (path != 'command') fail('a write of $path');
      if (writeAnswer case final answer?) return answer;
      final name = (sentBody(request)! as Map<String, Object?>)['name'];
      final fixture = switch (name) {
        'RefreshMovie' => 'library_command_refresh_all',
        'RssSync' => 'library_command_rss_sync',
        'MissingMoviesSearch' => 'library_command_missing_search',
        _ => fail('unexpected command $name'),
      };
      return replyJson(_read(version, fixture), status: 201);
    }
    if (path == 'command') return replyJson(running ?? const <Object?>[]);
    if (path == 'wanted/missing') {
      return countAnswer ?? replyJson(_read(version, 'library_missing_count'));
    }
    fail('unexpected read $path');
  }
}

class _Harness extends Harness {
  _Harness(_Server super.server, String super.version);

  LibraryCommands get commands =>
      RadarrModule().capability<CommandProvider>(context)! as LibraryCommands;
}

void main() {
  for (final version in _versions) {
    group('Radarr $version', () {
      for (final MapEntry(key: command, value: body) in _bodies.entries) {
        test('starts ${command.name} with exactly its body', () async {
          final server = _Server(version);

          final started = await succeed(
            _Harness(server, version).commands.startLibraryCommand(command),
          );

          final request = server.requests.single;
          expect(request.method, HttpMethod.post);
          expect(request.path, 'api/v3/command');
          expect(request.query, isEmpty);
          expect(sentBody(request), body);
          final accepted = _record(version, _fixtures[command]!);
          expect(started.id, accepted['id']);
          expect(started.name, body['name']);
          expect(started.isFinished, isFalse);
        });

        test('${command.name} is sent once and reports each failure', () async {
          for (final (failure, status) in writeFailures) {
            final server = _Server(version)
              ..writeAnswer = failedAnswer(failure, status: status);

            expect(
              await failureOf(
                _Harness(server, version).commands.startLibraryCommand(command),
              ),
              same(failure),
              reason: failure.runtimeType.toString(),
            );
            expect(server.requests, hasLength(1));
          }
        });
      }

      test('names the three commands it offers and no other', () {
        expect(
          _Harness(_Server(version), version).commands.libraryCommands,
          LibraryCommand.values.toSet(),
        );
      });

      test('says which of its commands are queued or started', () async {
        final server = _Server(version)
          ..running = [
            _record(version, 'library_command_rss_sync'),
            _record(version, 'library_command_missing_search'),
            {
              ..._record(version, 'library_command_refresh_all'),
              'status': 'completed',
              'result': 'successful',
            },
            {
              ..._record(version, 'library_command_rss_sync'),
              'name': 'CheckHealth',
              'id': 99,
            },
          ];

        final running = await succeed(
          _Harness(server, version).commands.runningLibraryCommands(),
        );

        expect(server.requests.single.path, 'api/v3/command');
        expect(running.keys, {
          LibraryCommand.rssSync,
          LibraryCommand.searchMissing,
        });
        expect(
          running[LibraryCommand.rssSync]!.id,
          _record(version, 'library_command_rss_sync')['id'],
        );
        expect(
          running[LibraryCommand.searchMissing]!.status,
          CommandStatus.values.byName(
            _record(version, 'library_command_missing_search')['status']!
                as String,
          ),
        );
      });

      test('says nothing is running when the list is empty', () async {
        final running = await succeed(
          _Harness(_Server(version), version).commands.runningLibraryCommands(),
        );

        expect(running, isEmpty);
      });

      test('counts the missing monitored movies with one read', () async {
        final server = _Server(version);

        final count = await succeed(
          _Harness(server, version).commands.missingCount(),
        );

        final request = server.requests.single;
        expect(request.path, 'api/v3/wanted/missing');
        expect(request.query['monitored'], ['true']);
        expect(request.query['pageSize'], ['1']);
        expect(
          count,
          (_read(version, 'library_missing_count')!
              as Map<String, Object?>)['totalRecords'],
        );
      });

      test('counts a page that holds many movies', () async {
        final server = _Server(version)
          ..countAnswer = replyJson({
            ..._record(version, 'library_missing_count'),
            'totalRecords': 4693,
          });

        expect(
          await succeed(_Harness(server, version).commands.missingCount()),
          4693,
        );
      });

      test('reports a count the server does not give', () async {
        final server = _Server(version)..countAnswer = reply('{"records":[]}');

        expect(
          await failureOf(_Harness(server, version).commands.missingCount()),
          isA<MalformedResponse>(),
        );
      });

      test('reports a refused count', () async {
        final server = _Server(version)
          ..countAnswer = failedAnswer(const Forbidden(), status: 403);

        expect(
          await failureOf(_Harness(server, version).commands.missingCount()),
          isA<Forbidden>(),
        );
      });
    });
  }
}

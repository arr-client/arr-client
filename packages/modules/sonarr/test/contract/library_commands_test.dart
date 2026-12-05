import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'manage_support.dart';
import 'support.dart';

const _versions = ['4.0.0.748', '4.0.20.3014', '5.0.0.3041'];

const _fixtures = {
  LibraryCommand.refreshAll: 'library_command_refresh_all',
  LibraryCommand.rssSync: 'library_command_rss_sync',
  LibraryCommand.searchMissing: 'library_command_missing_search',
};

const _bodies = <LibraryCommand, Map<String, Object?>>{
  LibraryCommand.refreshAll: {'name': 'RefreshSeries'},
  LibraryCommand.rssSync: {'name': 'RssSync'},
  LibraryCommand.searchMissing: {
    'name': 'MissingEpisodeSearch',
    'monitored': true,
  },
};

Object? _read(String version, String name) =>
    jsonDecode(File('test/fixtures/$version/$name.json').readAsStringSync());

Map<String, Object?> _record(String version, String name) =>
    _read(version, name)! as Map<String, Object?>;

class _Server extends FakeSonarr {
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
        'RefreshSeries' => 'library_command_refresh_all',
        'RssSync' => 'library_command_rss_sync',
        'MissingEpisodeSearch' => 'library_command_missing_search',
        _ => fail('unexpected command $name'),
      };
      return FakeSonarr.body(
        jsonEncode(_read(version, fixture)),
        status: 201,
        write: true,
      );
    }
    if (path == 'command') {
      return FakeSonarr.body(jsonEncode(running ?? const <Object?>[]));
    }
    if (path == 'wanted/missing') {
      return countAnswer ??
          FakeSonarr.body(jsonEncode(_read(version, 'library_missing_count')));
    }
    fail('unexpected read $path');
  }
}

LibraryCommands _commands(Harness harness) =>
    harness.commands as LibraryCommands;

void main() {
  for (final version in _versions) {
    group('Sonarr $version', () {
      for (final MapEntry(key: command, value: body) in _bodies.entries) {
        test('starts ${command.name} with exactly its body', () async {
          final server = _Server(version);

          final started = await ok(
            _commands(Harness(server: server)).startLibraryCommand(command),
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

        test('${command.name} reports each failure once', () async {
          for (final MapEntry(key: cause, value: (answer, expected))
              in writeFailures.entries) {
            final server = _Server(version)..writeAnswer = answer;

            final failure = await failureOf(
              _commands(Harness(server: server)).startLibraryCommand(command),
            );

            expect(failure.runtimeType, expected, reason: cause);
            expect(server.requests, hasLength(1), reason: cause);
          }
        });
      }

      test('names the three commands it offers and no other', () {
        expect(
          _commands(Harness(server: _Server(version))).libraryCommands,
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

        final running = await ok(
          _commands(Harness(server: server)).runningLibraryCommands(),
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
        final running = await ok(
          _commands(Harness(server: _Server(version))).runningLibraryCommands(),
        );

        expect(running, isEmpty);
      });

      test('counts the missing monitored episodes with one read', () async {
        final server = _Server(version);

        final count = await ok(
          _commands(Harness(server: server)).missingEpisodeCount(),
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

      test('counts a page that holds many episodes', () async {
        final server = _Server(version)
          ..countAnswer = FakeSonarr.body(
            jsonEncode({
              ...(_read(version, 'library_missing_count')!
                  as Map<String, Object?>),
              'totalRecords': 4693,
            }),
          );

        expect(
          await ok(_commands(Harness(server: server)).missingEpisodeCount()),
          4693,
        );
      });

      test('reports a count the server does not give', () async {
        final server = _Server(version)
          ..countAnswer = FakeSonarr.body('{"records":[]}');

        expect(
          await failureOf(
            _commands(Harness(server: server)).missingEpisodeCount(),
          ),
          isA<MalformedResponse>(),
        );
      });
    });
  }
}

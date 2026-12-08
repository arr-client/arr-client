import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _fixtures = {
  LibraryCommand.refreshAll: 'library_command_refresh_all',
  LibraryCommand.rssSync: 'library_command_rss_sync',
  LibraryCommand.searchMissing: 'library_command_missing_search',
};

const _bodies = <LibraryCommand, Map<String, Object?>>{
  LibraryCommand.refreshAll: {'name': 'RefreshArtist'},
  LibraryCommand.rssSync: {'name': 'RssSync'},
  LibraryCommand.searchMissing: {
    'name': 'MissingAlbumSearch',
    'monitored': true,
  },
};

LibraryCommands _commands(Harness harness) =>
    harness.commands as LibraryCommands;

void main() {
  test('the Lidarr commands are the library commands', () {
    expect(Harness().commands, isA<LibraryCommands>());
    expect(_commands(Harness()).libraryCommands, LibraryCommand.values.toSet());
  });

  for (final MapEntry(key: command, value: body) in _bodies.entries) {
    test('starts ${command.name} with exactly its body', () async {
      final harness = Harness();

      final started = await ok(_commands(harness).startLibraryCommand(command));

      final request = harness.server.requests.single;
      expect(request.method, HttpMethod.post);
      expect(request.path, 'api/v1/command');
      expect(request.query, isEmpty);
      expect(sentBody(request), body);
      final accepted = record(_fixtures[command]!);
      expect(started.id, accepted['id']);
      expect(started.name, body['name']);
      expect(started.isFinished, isFalse);
    });

    test('${command.name} reports each failure once', () async {
      for (final MapEntry(key: cause, value: (answer, expected))
          in writeFailures.entries) {
        final harness = Harness()..server.writeAnswer = answer;

        final failure = await failureOf(
          _commands(harness).startLibraryCommand(command),
        );

        expect(failure.runtimeType, expected, reason: cause);
        expect(harness.server.requests, hasLength(1), reason: cause);
      }
    });
  }

  test('says which of its commands are queued or started', () async {
    final harness = Harness()
      ..server.commandList = records('library_command_running');

    final running = await ok(_commands(harness).runningLibraryCommands());

    expect(harness.asked, [line(HttpMethod.get, 'command')]);
    expect(running.keys, {
      LibraryCommand.refreshAll,
      LibraryCommand.searchMissing,
    });
    final listed = records('library_command_running');
    expect(running[LibraryCommand.refreshAll]!.id, listed.first['id']);
    expect(running[LibraryCommand.refreshAll]!.isRunning, isTrue);
    expect(
      running[LibraryCommand.searchMissing]!.status,
      CommandStatus.started,
    );
  });

  test('ignores a finished command and one it does not offer', () async {
    final harness = Harness();
    final listed = records('library_command_running');
    harness.server.commandList = [
      for (final entry in listed)
        {
          ...entry,
          'status': entry['status'] == 'started'
              ? 'completed'
              : entry['status'],
        },
    ];

    final running = await ok(_commands(harness).runningLibraryCommands());

    expect(running, isEmpty);
  });

  test('says nothing is running when the list is empty', () async {
    final harness = Harness()..server.commandList = [];

    expect(await ok(_commands(harness).runningLibraryCommands()), isEmpty);
  });

  test('reports a failed read of the running commands', () async {
    final harness = Harness()..server.goOffline();

    expect(
      (await failureOf(_commands(harness).runningLibraryCommands()))
          .runtimeType,
      Unreachable,
    );
  });

  test('counts the missing monitored albums with one read', () async {
    final harness = Harness();
    harness.server.overrides['wanted/missing'] = FakeLidarr.body(
      jsonEncode(record('library_missing_count')),
    );

    final count = await ok(_commands(harness).missingCount());

    final request = harness.server.requests.single;
    expect(request.path, 'api/v1/wanted/missing');
    expect(request.query['monitored'], ['true']);
    expect(request.query['pageSize'], ['1']);
    expect(count, record('library_missing_count')['totalRecords']);
  });

  test('reports a missing count that could not be read', () async {
    final harness = Harness();
    harness.server.overrides['wanted/missing'] = FakeLidarr.body('{}');

    expect(
      (await failureOf(_commands(harness).missingCount())).runtimeType,
      MalformedResponse,
    );
  });
}

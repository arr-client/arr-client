import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _names = {
  LibraryCommand.refreshAll: 'RefreshAuthor',
  LibraryCommand.rssSync: 'RssSync',
  LibraryCommand.searchMissing: 'MissingBookSearch',
};

LibraryCommands _commands(Harness harness) =>
    harness.commands as LibraryCommands;

void main() {
  test('the Readarr commands are the library commands', () {
    expect(Harness().commands, isA<LibraryCommands>());
    expect(_commands(Harness()).libraryCommands, LibraryCommand.values.toSet());
  });

  for (final MapEntry(key: command, value: name) in _names.entries) {
    test('starts ${command.name} with its name and nothing else', () async {
      final harness = Harness();

      final started = await ok(_commands(harness).startLibraryCommand(command));

      final request = harness.server.requests.single;
      expect(request.method, HttpMethod.post);
      expect(request.path, 'api/v1/command');
      expect(request.query, isEmpty);
      expect(sentBody(request), {'name': name});
      final accepted = record(libraryCommandFixtures[name]!);
      expect(started.id, accepted['id']);
      expect(started.name, name);
      expect(started.isFinished, isFalse);
    });

    test('Bookshelf answered ${command.name} the same way', () {
      final accepted = record(libraryCommandFixtures[name]!, bookshelfVersion);

      expect(accepted['name'], name);
      expect(accepted['id'], isA<int>());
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

  for (final version in [recordedVersion, bookshelfVersion]) {
    test('says which of its commands $version still runs', () async {
      final harness = Harness()
        ..server.commandList = records('library_command_running', version);

      final running = await ok(_commands(harness).runningLibraryCommands());

      expect(harness.asked, [line(HttpMethod.get, 'command')]);
      expect(running.keys, {
        LibraryCommand.rssSync,
        LibraryCommand.searchMissing,
      });
      expect(
        running[LibraryCommand.searchMissing]!.status,
        CommandStatus.started,
      );
    });
  }

  test('a queued update of the library is running', () async {
    final harness = Harness();
    harness.server.commandList = [
      for (final entry in records('library_command_running'))
        if (entry['name'] == 'RefreshAuthor') {...entry, 'status': 'queued'},
    ];

    final running = await ok(_commands(harness).runningLibraryCommands());

    expect(running.keys, {LibraryCommand.refreshAll});
  });

  test('ignores finished commands', () async {
    final harness = Harness()..server.commandList = records('command_list');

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

  test('counts the missing monitored books with one read', () async {
    final harness = Harness();

    final count = await ok(_commands(harness).missingCount());

    final request = harness.server.requests.single;
    expect(request.path, 'api/v1/wanted/missing');
    expect(request.query['monitored'], ['true']);
    expect(request.query['pageSize'], ['1']);
    expect(count, record('overview_wanted_missing')['totalRecords']);
  });

  test('reads a count of none as recorded', () async {
    for (final version in [recordedVersion, bookshelfVersion]) {
      final harness = Harness();
      harness.server.overrides['wanted/missing'] = FakeReadarr.body(
        jsonEncode(record('library_missing_count', version)),
      );

      expect(await ok(_commands(harness).missingCount()), 0);
    }
  });

  test('reports a missing count that could not be read', () async {
    final harness = Harness();
    harness.server.overrides['wanted/missing'] = FakeReadarr.body('{}');

    expect(
      (await failureOf(_commands(harness).missingCount())).runtimeType,
      MalformedResponse,
    );
  });
}

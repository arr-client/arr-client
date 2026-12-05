library;

import 'dart:async';

import 'package:arr_client/features/server_commands/server_commands_controller.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

Finder _tile(String label) => find.widgetWithText(ListTile, label);

bool _enabled(WidgetTester tester, String label) =>
    tester.widget<ListTile>(_tile(label)).enabled;

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(_tile(label));
  await tester.pumpAndSettle();
}

Future<void> _confirm(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(FilledButton, label));
  await tester.pumpAndSettle();
}

Future<void> _wait(WidgetTester tester, [int seconds = 3]) async {
  await tester.pump(Duration(seconds: seconds));
  await tester.pump();
}

void main() {
  testWidgets('offers the three commands and sends nothing by itself', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester);
    await harness.pump(tester);

    expect(find.text('Update all'), findsOneWidget);
    expect(find.text('RSS sync'), findsOneWidget);
    expect(find.text('Search all missing'), findsOneWidget);
    expect(harness.commands.started, isEmpty);
    expect(harness.commands.runningReads, 1);
    await harness.stop(tester);
  });

  testWidgets('Update all says what it does and sends nothing when cancelled', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester);
    await harness.pump(tester);

    await _tap(tester, 'Update all');

    expect(find.text('Update all series?'), findsOneWidget);
    expect(find.textContaining('several minutes'), findsOneWidget);
    expect(find.textContaining('metadata source'), findsWidgets);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(harness.commands.started, isEmpty);
    expect(_enabled(tester, 'Update all'), isTrue);
    await harness.stop(tester);
  });

  testWidgets('RSS sync names its cost to the indexers', (tester) async {
    final harness = await CommandsHarness.start(tester);
    await harness.pump(tester);

    await _tap(tester, 'RSS sync');

    expect(find.text('Run an RSS sync?'), findsOneWidget);
    expect(find.textContaining('every indexer'), findsWidgets);
    await _confirm(tester, 'Run RSS sync');
    expect(harness.commands.started, [LibraryCommand.rssSync]);
    await harness.stop(tester);
  });

  testWidgets('a confirmed command is sent once, announced and held', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester);
    await harness.pump(tester);

    await _tap(tester, 'Update all');
    await _confirm(tester, 'Update all');

    expect(harness.commands.started, [LibraryCommand.refreshAll]);
    expect(find.text('Update all started on Shows.'), findsOneWidget);
    expect(find.text('Queued'), findsOneWidget);
    expect(_enabled(tester, 'Update all'), isFalse);
    expect(_enabled(tester, 'RSS sync'), isTrue);

    await tester.tap(_tile('Update all'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Update all series?'), findsNothing);
    expect(harness.commands.started, hasLength(1));
    await harness.stop(tester);
  });

  testWidgets('Search all missing gives the number and the cost', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester);
    await harness.pump(tester);

    await _tap(tester, 'Search all missing');

    expect(find.text('Search all missing episodes?'), findsOneWidget);
    expect(find.textContaining('4,693 missing monitored episodes'), findsOne);
    expect(find.textContaining('hundreds of searches'), findsOneWidget);
    expect(find.textContaining('limits of your indexers'), findsOneWidget);
    await _confirm(tester, 'Search all missing');
    expect(harness.commands.started, [LibraryCommand.searchMissing]);
    await harness.stop(tester);
  });

  testWidgets('Search all missing says so when the number is not known', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester);
    harness.commands.missingFailure = const Unreachable();
    await harness.pump(tester);

    await _tap(tester, 'Search all missing');

    expect(find.textContaining('could not be read'), findsOneWidget);
    expect(find.textContaining('hundreds of searches'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('Search all missing with nothing missing asks nothing', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester);
    harness.commands.missing = 0;
    await harness.pump(tester);

    await _tap(tester, 'Search all missing');

    expect(find.textContaining('no missing monitored episodes'), findsOne);
    expect(find.text('Search all missing episodes?'), findsNothing);
    expect(harness.commands.started, isEmpty);
    await harness.stop(tester);
  });

  testWidgets('a command the server already runs cannot be started', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester);
    harness.commands.running[LibraryCommand.rssSync] = serverTask(
      7,
      LibraryCommand.rssSync,
    );
    await harness.pump(tester);

    expect(find.text('Running'), findsOneWidget);
    expect(_enabled(tester, 'RSS sync'), isFalse);
    await tester.tap(_tile('RSS sync'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Run an RSS sync?'), findsNothing);
    expect(harness.commands.started, isEmpty);
    await harness.stop(tester);
  });

  for (final command in [
    (LibraryCommand.searchMissing, 'Search all missing'),
    (LibraryCommand.rssSync, 'RSS sync'),
    (LibraryCommand.refreshAll, 'Update all'),
  ]) {
    testWidgets('nothing is sent when what runs cannot be read, ${command.$2}, '
        'and a retry sends once', (tester) async {
      final harness = await CommandsHarness.start(tester);
      await harness.pump(tester);
      harness.commands.runningFailure = const Unreachable();

      await _tap(tester, command.$2);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(FilledButton),
        ),
      );
      await tester.pumpAndSettle();

      expect(harness.commands.started, isEmpty);
      expect(find.textContaining('Shows: '), findsNWidgets(2));
      expect(find.text('Failed'), findsOneWidget);
      expect(_enabled(tester, command.$2), isTrue);

      harness.commands.runningFailure = null;
      await _tap(tester, command.$2);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(FilledButton),
        ),
      );
      await tester.pumpAndSettle();

      expect(harness.commands.started, [command.$1]);
      await harness.stop(tester);
    });
  }

  testWidgets('a second start while the first is being checked is refused', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester);
    await harness.pump(tester);
    final controller = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold)),
    ).read(serverCommandsProvider(harness.id).notifier);
    harness.commands.runningGate = Completer<void>();

    final first = controller.start(LibraryCommand.rssSync);
    await tester.pump();
    final second = await controller.start(LibraryCommand.rssSync);
    harness.commands.runningGate!.complete();
    final sent = await first;

    expect(second, isA<CommandAlreadyRunning>());
    expect(sent, isA<CommandStarted>());
    expect(harness.commands.started, [LibraryCommand.rssSync]);
    await tester.pumpAndSettle();
    await harness.stop(tester);
  });

  testWidgets('a second tap while the first question is prepared asks once', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester);
    await harness.pump(tester);
    final controller = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold)),
    ).read(serverCommandsProvider(harness.id).notifier);

    expect(controller.beginAsking(LibraryCommand.searchMissing), isTrue);
    expect(controller.beginAsking(LibraryCommand.searchMissing), isFalse);
    await tester.tap(_tile('Search all missing'));
    await tester.pumpAndSettle();
    expect(find.text('Search all missing episodes?'), findsNothing);
    controller.endAsking(LibraryCommand.searchMissing);
    expect(controller.beginAsking(LibraryCommand.searchMissing), isTrue);
    controller.endAsking(LibraryCommand.searchMissing);
    await harness.stop(tester);
  });

  testWidgets('a queued command shows as queued and holds the button', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester);
    harness.commands.running[LibraryCommand.refreshAll] = serverTask(
      7,
      LibraryCommand.refreshAll,
      status: CommandStatus.queued,
    );
    await harness.pump(tester);

    expect(find.text('Queued'), findsOneWidget);
    expect(_enabled(tester, 'Update all'), isFalse);
    await harness.stop(tester);
  });

  testWidgets('a command that began elsewhere meanwhile is not sent again', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester);
    await harness.pump(tester);
    expect(_enabled(tester, 'RSS sync'), isTrue);
    harness.commands.running[LibraryCommand.rssSync] = serverTask(
      7,
      LibraryCommand.rssSync,
    );

    await _tap(tester, 'RSS sync');
    await _confirm(tester, 'Run RSS sync');

    expect(harness.commands.started, isEmpty);
    expect(find.text('RSS sync is already running on Shows.'), findsOneWidget);
    expect(_enabled(tester, 'RSS sync'), isFalse);
    await harness.stop(tester);
  });

  testWidgets('a refusal is said and the command can be tried again', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester);
    harness.commands.startFailure = const Forbidden();
    await harness.pump(tester);

    await _tap(tester, 'RSS sync');
    await _confirm(tester, 'Run RSS sync');

    expect(find.textContaining('Shows: '), findsOneWidget);
    expect(find.text('Failed'), findsOneWidget);
    expect(_enabled(tester, 'RSS sync'), isTrue);
    await harness.stop(tester);
  });

  testWidgets('a lost answer says the outcome is not known', (tester) async {
    final harness = await CommandsHarness.start(tester);
    harness.commands.startFailure = const OutcomeUnknown();
    await harness.pump(tester);

    await _tap(tester, 'Update all');
    await _confirm(tester, 'Update all');

    expect(
      find.textContaining('Could not tell whether Update all started'),
      findsOneWidget,
    );
    expect(find.text('Outcome unknown'), findsOneWidget);
    expect(harness.commands.runningReads, greaterThan(2));
    await harness.stop(tester);
  });

  testWidgets('follows a command from queued to done', (tester) async {
    final harness = await CommandsHarness.start(tester);
    await harness.pump(tester);
    await _tap(tester, 'RSS sync');
    await _confirm(tester, 'Run RSS sync');
    expect(find.text('Queued'), findsOneWidget);

    harness.commands.running[LibraryCommand.rssSync] = serverTask(
      100,
      LibraryCommand.rssSync,
    );
    await _wait(tester);
    expect(find.text('Running'), findsOneWidget);
    expect(_enabled(tester, 'RSS sync'), isFalse);

    harness.commands.running.clear();
    harness.commands.status = (id) => Command(
      id: id,
      name: 'RssSync',
      status: CommandStatus.completed,
      result: CommandResult.successful,
    );
    await _wait(tester);

    expect(find.text('Done'), findsOneWidget);
    expect(_enabled(tester, 'RSS sync'), isTrue);
    await harness.stop(tester);
  });

  testWidgets('says when a command failed on the server', (tester) async {
    final harness = await CommandsHarness.start(tester);
    await harness.pump(tester);
    await _tap(tester, 'Update all');
    await _confirm(tester, 'Update all');

    harness.commands.status = (id) => Command(
      id: id,
      name: 'RefreshSeries',
      status: CommandStatus.failed,
      message: 'Disk full',
    );
    await _wait(tester);

    expect(find.text('Failed'), findsOneWidget);
    expect(find.text('Disk full'), findsOneWidget);
    expect(_enabled(tester, 'Update all'), isTrue);
    await harness.stop(tester);
  });

  testWidgets('says so when the server stops listing a command', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester);
    await harness.pump(tester);
    await _tap(tester, 'Update all');
    await _confirm(tester, 'Update all');
    harness.commands.status = (id) => throw StateError('gone');

    for (var i = 0; i < 4; i++) {
      await _wait(tester);
    }

    expect(find.text('Outcome unknown'), findsOneWidget);
    expect(find.textContaining('no longer lists'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('says when it cannot read what runs and offers another try', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester);
    harness.commands.runningFailure = const Unreachable();
    await harness.pump(tester);

    expect(find.textContaining('Could not read what is running'), findsOne);
    harness.commands.runningFailure = null;
    harness.commands.running[LibraryCommand.refreshAll] = serverTask(
      3,
      LibraryCommand.refreshAll,
    );
    await tester.tap(find.text('Check again'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not read what is running'), findsNothing);
    expect(_enabled(tester, 'Update all'), isFalse);
    await harness.stop(tester);
  });
}

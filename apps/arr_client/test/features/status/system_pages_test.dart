library;

import 'package:arr_client/features/status/event_details.dart';
import 'package:arr_client/features/status/events_controller.dart';
import 'package:arr_client/features/status/events_screen.dart';
import 'package:arr_client/features/status/status_screen.dart';
import 'package:arr_client/features/status/tasks_screen.dart';
import 'package:arr_client/features/status/updates_screen.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import 'support.dart';
import 'system_support.dart';

Color? _colorOf(WidgetTester tester, String text) => tester
    .widget<Material>(
      find.ancestor(of: find.text(text), matching: find.byType(Material)).first,
    )
    .color;

Finder _spoken(String pattern) => find.bySemanticsLabel(RegExp(pattern));

Future<StatusHarness> _start(
  WidgetTester tester,
  Widget Function(String id) screen, {
  Size size = const Size(400, 4000),
  double textScale = 1,
  bool trueBlack = false,
  void Function(StatusHarness harness)? seed,
}) async {
  final harness = await StatusHarness.start(tester, size: size);
  (seed ?? seedSystem)(harness);
  await harness.pump(
    tester,
    screen: screen,
    textScale: textScale,
    trueBlack: trueBlack,
  );
  return harness;
}

TasksScreen _tasks(String id) => TasksScreen(instanceId: id);
UpdatesScreen _updates(String id) => UpdatesScreen(instanceId: id);
EventsScreen _events(String id) => EventsScreen(instanceId: id);

void main() {
  group('scheduled tasks', () {
    testWidgets('each task says its state, repeat, last run and next run', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final harness = await _start(tester, _tasks);

      expect(
        _spoken(r'^Running\. Rss Sync\. Repeats every 15 minutes\. '),
        findsOneWidget,
      );
      expect(
        _spoken(
          r'^Queued\. Refresh Series\. Repeats every 12 hours\. Last run .*'
          r'Last run took 3 minutes\. Next run ',
        ),
        findsOneWidget,
      );
      expect(
        _spoken(
          r'^Overdue\. Check Health\. Repeats every 6 hours\. Last run .*'
          r'Last run took less than a second\. Next run ',
        ),
        findsOneWidget,
      );
      expect(
        _spoken(
          r'^Scheduled\. Housekeeping\. Repeats every 1 day\. Last run .*'
          r'Last run took 1 minute\. Next run ',
        ),
        findsOneWidget,
      );
      expect(
        _spoken(
          r'^Scheduled\. Backup\. Repeats every 7 days\. '
          r'Has not run since the server started\. Next run ',
        ),
        findsOneWidget,
      );
      expect(
        _spoken(
          r'^Scheduled\. Manual Task\. Does not repeat\. '
          r'Has not run since the server started\. No next run planned$',
        ),
        findsOneWidget,
      );
      semantics.dispose();
      await harness.stop(tester);
    });

    testWidgets('running and queued first, then overdue, then by next run', (
      tester,
    ) async {
      final harness = await _start(tester, _tasks);

      double top(String name) => tester.getTopLeft(find.text(name).last).dy;
      final order = [
        'Rss Sync',
        'Refresh Series',
        'Check Health',
        'Housekeeping',
        'Backup',
        'Manual Task',
      ];
      final positions = [for (final name in order) top(name)];
      expect(positions, [...positions]..sort());
      await harness.stop(tester);
    });

    testWidgets('a task that never ran shows no last run and no duration', (
      tester,
    ) async {
      final harness = await _start(tester, _tasks);

      expect(
        find.text('Has not run since the server started'),
        findsNWidgets(2),
      );
      expect(find.textContaining('Last run took'), findsNWidgets(4));
      await harness.stop(tester);
    });

    testWidgets('a task is overdue only five minutes after its next run', (
      tester,
    ) async {
      final harness = await _start(
        tester,
        _tasks,
        seed: (harness) {
          seedSystem(harness);
          harness.server.tasks = [];
          harness.server.scheduled = [
            ScheduledTask(
              id: 1,
              name: 'Four late',
              interval: const Duration(minutes: 5),
              nextRun: noon.subtract(const Duration(minutes: 4)),
            ),
            ScheduledTask(
              id: 2,
              name: 'Six late',
              interval: const Duration(minutes: 5),
              nextRun: noon.subtract(const Duration(minutes: 6)),
            ),
          ];
        },
      );

      expect(_spoken(r'^Scheduled\. Four late\.'), findsOneWidget);
      expect(_spoken(r'^Overdue\. Six late\.'), findsOneWidget);
      await harness.stop(tester);
    });

    testWidgets('takes the row colours from the shared state tokens', (
      tester,
    ) async {
      final harness = await _start(tester, _tasks);
      final tones = ItemStateColors.light;

      expect(_colorOf(tester, 'Check Health'), tones.needsAttention.container);
      expect(_colorOf(tester, 'Backup'), tones.unreleased.container);
      expect(_colorOf(tester, 'Housekeeping'), tones.unreleased.container);
      await harness.stop(tester);
    });

    testWidgets('lists the running commands from the command list too', (
      tester,
    ) async {
      final harness = await _start(tester, _tasks);

      expect(find.text('Running now'), findsOneWidget);
      expect(find.text('Scheduled'), findsWidgets);
      await harness.stop(tester);
    });

    testWidgets('says so when the server has no scheduled task', (
      tester,
    ) async {
      final harness = await _start(
        tester,
        _tasks,
        seed: (harness) => seedStatus(harness),
      );

      expect(
        find.text('The server reports no scheduled tasks.'),
        findsOneWidget,
      );
      await harness.stop(tester);
    });

    testWidgets('the scheduled list fails and retries on its own', (
      tester,
    ) async {
      final harness = await StatusHarness.start(tester);
      seedSystem(harness);
      harness.server.failures['task'] = const Unreachable();
      await harness.pump(tester, screen: _tasks);

      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Rss Sync'), findsOneWidget);
      expect(find.text('Backup'), findsNothing);

      harness.server.failures.remove('task');
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Backup'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
      await harness.stop(tester);
    });

    testWidgets('refresh reads both lists again and nothing else', (
      tester,
    ) async {
      final harness = await _start(tester, _tasks);

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(harness.server.reads, {'command': 2, 'task': 2});
      await harness.stop(tester);
    });
  });

  group('updates', () {
    testWidgets('says an update is available and names both versions', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final harness = await _start(tester, _updates);

      expect(
        _spoken(
          r'^Update available\. Installed: 4\.0\.20\.3014\. '
          r'Latest: 4\.0\.21\.3100\. Released ',
        ),
        findsOneWidget,
      );
      expect(
        _colorOf(tester, 'Update available'),
        ItemStateColors.light.needsAttention.container,
      );
      semantics.dispose();
      await harness.stop(tester);
    });

    testWidgets('says it is up to date when the latest is installed', (
      tester,
    ) async {
      final harness = await _start(
        tester,
        _updates,
        seed: (harness) {
          seedSystem(harness);
          harness.server.updates = seedUpdates(installedIsLatest: true);
        },
      );

      expect(find.text('Up to date'), findsOneWidget);
      expect(find.text('Update available'), findsNothing);
      expect(
        _colorOf(tester, 'Up to date'),
        ItemStateColors.light.downloaded.container,
      );
      await harness.stop(tester);
    });

    testWidgets('a running build newer than the feed head is up to date', (
      tester,
    ) async {
      final harness = await _start(
        tester,
        _updates,
        seed: (harness) {
          seedSystem(harness);
          harness.server.updates = [
            ServerUpdate(
              version: '4.0.21.3100',
              installed: false,
              latest: true,
              installable: false,
            ),
          ];
        },
      );

      expect(find.text('Up to date'), findsOneWidget);
      expect(find.text('Update available'), findsNothing);
      await harness.stop(tester);
    });

    testWidgets('says the state is not known when no version is the latest', (
      tester,
    ) async {
      final harness = await _start(
        tester,
        _updates,
        seed: (harness) {
          seedSystem(harness);
          harness.server.updates = [
            for (final update in seedUpdates())
              ServerUpdate(
                version: update.version,
                installed: update.installed,
                latest: false,
              ),
          ];
        },
      );

      expect(find.text('Update state not known'), findsOneWidget);
      expect(find.text('Update available'), findsNothing);
      await harness.stop(tester);
    });

    testWidgets('says the installed version is not in the list', (
      tester,
    ) async {
      final harness = await _start(
        tester,
        _updates,
        seed: (harness) {
          seedSystem(harness);
          harness.server.updates = [
            ServerUpdate(version: '5.0.0.1', installed: false, latest: true),
          ];
        },
      );

      expect(find.text('Installed version is not in the list'), findsOneWidget);
      expect(find.text('Update available'), findsOneWidget);
      await harness.stop(tester);
    });

    testWidgets('states that updating is done on the server', (tester) async {
      final harness = await _start(tester, _updates);

      expect(find.text('Update on the server'), findsOneWidget);
      expect(
        find.textContaining('This app cannot update the server.'),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(UpdatesBody),
          matching: find.byWidgetPredicate(
            (widget) => widget is ButtonStyleButton,
          ),
        ),
        findsNothing,
      );
      await harness.stop(tester);
    });

    testWidgets('shows the changes of the latest as text, the rest folded', (
      tester,
    ) async {
      final harness = await _start(tester, _updates);

      expect(find.text('• Add a thing'), findsOneWidget);
      expect(find.text('• Fix a crash on start'), findsOneWidget);
      expect(find.text('• Older feature'), findsNothing);

      await tester.tap(find.text('4.0.20.3014').last);
      await tester.pumpAndSettle();

      expect(find.text('• Older feature'), findsOneWidget);
      expect(find.text('• Older fix'), findsOneWidget);

      await tester.tap(find.text('4.0.19.2979'));
      await tester.pumpAndSettle();

      expect(
        find.text('No changes are listed for this version.'),
        findsOneWidget,
      );
      await harness.stop(tester);
    });

    testWidgets('tags the installed and the latest version with words', (
      tester,
    ) async {
      final harness = await _start(tester, _updates);

      expect(find.textContaining('Latest · Released'), findsOneWidget);
      expect(find.textContaining('Installed · Released'), findsOneWidget);
      await harness.stop(tester);
    });

    testWidgets('a failing read has a retry and nothing invented', (
      tester,
    ) async {
      final harness = await StatusHarness.start(tester);
      seedSystem(harness);
      harness.server.failures['update'] = const Unreachable();
      await harness.pump(tester, screen: _updates);

      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Up to date'), findsNothing);
      expect(find.text('Update available'), findsNothing);
      await harness.stop(tester);
    });

    testWidgets('says when the server lists no version', (tester) async {
      final harness = await _start(
        tester,
        _updates,
        seed: (harness) {
          seedSystem(harness);
          harness.server.updates = [];
        },
      );

      expect(find.text('The server lists no versions.'), findsOneWidget);
      expect(find.text('Update on the server'), findsOneWidget);
      await harness.stop(tester);
    });
  });

  group('events', () {
    testWidgets('start on warnings and errors, newest page of 50', (
      tester,
    ) async {
      final harness = await _start(
        tester,
        _events,
        seed: (harness) {
          seedSystem(harness);
          harness.server.events = seedEvents(120);
        },
      );

      expect(harness.server.eventRequests, [
        (atLeast: ServerLogLevel.warn, page: 1, pageSize: 50),
      ]);
      expect(find.text('50 of 120 events'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Show older events'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Show older events'), findsOneWidget);
      await harness.stop(tester);
    });

    testWidgets('each level reads as an icon and a word, with its colour', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final harness = await _start(
        tester,
        _events,
        seed: (harness) {
          seedSystem(harness);
          harness.server.events = [
            for (final (index, level) in ServerLogLevel.values.indexed)
              ServerLogEntry(
                id: index + 1,
                level: level,
                message: 'Message ${level.name}',
              ),
          ];
        },
      );
      await tester.tap(find.byKey(ValueKey(EventFilter.all)));
      await tester.pumpAndSettle();

      final tones = ServiceStatusColors.light;
      for (final (word, level, tone, icon) in [
        (
          'Fatal',
          ServerLogLevel.fatal,
          tones.problem,
          Icons.dangerous_outlined,
        ),
        ('Error', ServerLogLevel.error, tones.problem, Icons.error_outline),
        (
          'Warning',
          ServerLogLevel.warn,
          tones.warning,
          Icons.warning_amber_outlined,
        ),
        ('Info', ServerLogLevel.info, tones.neutral, Icons.info_outline),
        (
          'Debug',
          ServerLogLevel.debug,
          tones.neutral,
          Icons.bug_report_outlined,
        ),
        ('Trace', ServerLogLevel.trace, tones.neutral, Icons.short_text),
        (
          'Unknown level',
          ServerLogLevel.unknown,
          tones.neutral,
          Icons.help_outline,
        ),
      ]) {
        final message = 'Message ${level.name}';
        expect(_spoken('^$word\\. $message\$'), findsOneWidget, reason: word);
        expect(_colorOf(tester, message), tone.container, reason: word);
        expect(
          find.descendant(
            of: find
                .ancestor(
                  of: find.text(message),
                  matching: find.byType(Material),
                )
                .first,
            matching: find.byIcon(icon),
          ),
          findsOneWidget,
          reason: word,
        );
      }
      semantics.dispose();
      await harness.stop(tester);
    });

    testWidgets('the filter asks the server for that level and starts over', (
      tester,
    ) async {
      final harness = await _start(
        tester,
        _events,
        seed: (harness) {
          seedSystem(harness);
          harness.server.events = [
            const ServerLogEntry(
              id: 900,
              level: ServerLogLevel.info,
              message: 'Only in everything',
            ),
            ...seedEvents(60),
          ];
        },
      );
      expect(find.text('Only in everything'), findsNothing);

      await tester.tap(find.text('Everything'));
      await tester.pumpAndSettle();
      expect(find.text('Only in everything'), findsOneWidget);

      await tester.tap(find.text('Errors only'));
      await tester.pumpAndSettle();
      expect(find.text('Only in everything'), findsNothing);
      expect(find.text('8 of 8 events'), findsOneWidget);

      expect(harness.server.eventRequests, [
        (atLeast: ServerLogLevel.warn, page: 1, pageSize: 50),
        (atLeast: null, page: 1, pageSize: 50),
        (atLeast: ServerLogLevel.error, page: 1, pageSize: 50),
      ]);
      await harness.stop(tester);
    });

    testWidgets('older events load page by page and stop at the cap', (
      tester,
    ) async {
      final harness = await _start(
        tester,
        _events,
        seed: (harness) {
          seedSystem(harness);
          harness.server.events = seedEvents(620);
        },
      );
      final scrollable = find.byType(Scrollable).first;

      for (var page = 2; page <= 10; page++) {
        await tester.scrollUntilVisible(
          find.text('Show older events'),
          400,
          scrollable: scrollable,
        );
        await tester.tap(find.text('Show older events'));
        await tester.pumpAndSettle();
      }

      expect(harness.server.eventRequests.map((request) => request.page), [
        for (var page = 1; page <= 10; page++) page,
      ]);
      await tester.scrollUntilVisible(
        find.text(
          'The newest 500 events are shown. Older ones stay on the server.',
        ),
        400,
        scrollable: scrollable,
      );
      expect(find.text('Show older events'), findsNothing);
      await harness.stop(tester);
    });

    testWidgets('an older page that fails can be tried again', (tester) async {
      final harness = await _start(
        tester,
        _events,
        seed: (harness) {
          seedSystem(harness);
          harness.server.events = seedEvents(120);
        },
      );
      final scrollable = find.byType(Scrollable).first;
      harness.server.failures['log'] = const Unreachable();
      await tester.scrollUntilVisible(
        find.text('Show older events'),
        400,
        scrollable: scrollable,
      );
      await tester.tap(find.text('Show older events'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Retry older events'),
        400,
        scrollable: scrollable,
      );

      harness.server.failures.remove('log');
      await tester.tap(find.text('Retry older events'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('100 of 120 events'),
        -400,
        scrollable: scrollable,
      );
      expect(find.text('100 of 120 events'), findsOneWidget);
      await harness.stop(tester);
    });

    testWidgets('a failing first read has a retry', (tester) async {
      final harness = await StatusHarness.start(tester);
      seedSystem(harness);
      harness.server.failures['log'] = const Unreachable();
      await harness.pump(tester, screen: _events);

      expect(find.text('Retry'), findsOneWidget);
      expect(find.textContaining('events'), findsNothing);

      harness.server.failures.remove('log');
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsNothing);
      expect(find.text('Event number 12 happened'), findsOneWidget);
      await harness.stop(tester);
    });

    testWidgets('says so when the server holds no event at the level', (
      tester,
    ) async {
      final harness = await _start(
        tester,
        _events,
        seed: (harness) {
          seedSystem(harness);
          harness.server.events = [];
        },
      );

      expect(find.text('No events at this level.'), findsOneWidget);
      await harness.stop(tester);
    });

    testWidgets('a row opens its detail with time, source and message', (
      tester,
    ) async {
      final harness = await _start(
        tester,
        _events,
        seed: (harness) {
          seedSystem(harness);
          harness.server.events = [
            ServerLogEntry(
              id: 1,
              level: ServerLogLevel.error,
              message: 'The task failed',
              time: DateTime.utc(2026, 11, 26, 11, 30),
              logger: 'CommandExecutor',
              exception: 'Sonarr.Failure: it broke\n   at Sonarr.Run()',
              exceptionType: 'Sonarr.Failure',
            ),
          ];
        },
      );

      await tester.tap(find.text('The task failed'));
      await tester.pumpAndSettle();

      final sheet = find.byType(EventDetails);
      expect(sheet, findsOneWidget);
      expect(
        find.descendant(of: sheet, matching: find.text('Error')),
        findsOneWidget,
      );
      expect(find.text('Source: CommandExecutor'), findsOneWidget);
      expect(find.textContaining('Time: '), findsOneWidget);
      expect(
        find.descendant(of: sheet, matching: find.text('The task failed')),
        findsOneWidget,
      );
      expect(
        find.text('Sonarr.Failure: it broke\n   at Sonarr.Run()'),
        findsOneWidget,
      );

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      await harness.stop(tester);
    });

    testWidgets('copies the message and the exception whole', (tester) async {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final harness = await _start(
        tester,
        _events,
        seed: (harness) {
          seedSystem(harness);
          harness.server.events = [
            const ServerLogEntry(
              id: 1,
              level: ServerLogLevel.warn,
              message: 'Line one\nLine two',
              exception: 'Trace\n   at A()',
            ),
          ];
        },
      );

      await tester.tap(find.text('Line one Line two'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy message'));
      await tester.pumpAndSettle();

      expect(copied, ['Line one\nLine two']);
      expect(find.text('Copied'), findsOneWidget);
      expect(find.text('Copy message'), findsNothing);

      await tester.ensureVisible(find.text('Copy exception'));
      await tester.tap(find.text('Copy exception'));
      await tester.pumpAndSettle();

      expect(copied, ['Line one\nLine two', 'Trace\n   at A()']);
      await harness.stop(tester);
    });

    testWidgets('a very long exception is cut and says so', (tester) async {
      final huge = 'x' * 30000;
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final harness = await _start(
        tester,
        _events,
        seed: (harness) {
          seedSystem(harness);
          harness.server.events = [
            ServerLogEntry(
              id: 1,
              level: ServerLogLevel.error,
              message: 'Short',
              exception: huge,
            ),
          ];
        },
      );

      await tester.tap(find.text('Short'));
      await tester.pumpAndSettle();

      expect(
        find.text('Shortened to the first 20,000 characters.'),
        findsOneWidget,
      );
      expect(find.text('x' * 20000), findsOneWidget);
      await tester.ensureVisible(find.text('Copy exception'));
      await tester.tap(find.text('Copy exception'));
      await tester.pumpAndSettle();
      expect(copied.single.length, 20000);
      await harness.stop(tester);
    });

    testWidgets(
      'a long message is previewed in the row and whole in the detail',
      (tester) async {
        final long = List.filled(100, 'word').join(' ');
        final harness = await _start(
          tester,
          _events,
          seed: (harness) {
            seedSystem(harness);
            harness.server.events = [
              ServerLogEntry(id: 1, level: ServerLogLevel.warn, message: long),
            ];
          },
        );

        expect(find.text(long), findsNothing);
        expect(
          find.textContaining('word word word', findRichText: true),
          findsOneWidget,
        );

        await tester.tap(find.textContaining('word word word'));
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byType(EventDetails),
            matching: find.text(long),
          ),
          findsOneWidget,
        );
        await harness.stop(tester);
      },
    );

    testWidgets('a row and the controls are at least 48 dp', (tester) async {
      final harness = await _start(tester, _events);

      for (final label in [
        'Warnings and errors',
        'Errors only',
        'Everything',
      ]) {
        final size = tester.getSize(
          find
              .ancestor(of: find.text(label), matching: find.byType(ChoiceChip))
              .first,
        );
        expect(size.height, greaterThanOrEqualTo(48), reason: label);
      }
      expect(
        tester.getSize(find.text('Event number 12 happened')).height,
        greaterThan(0),
      );
      final row = find.ancestor(
        of: find.text('Event number 12 happened'),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(row.first).height, greaterThanOrEqualTo(48));
      await harness.stop(tester);
    });

    testWidgets('only reads: nothing but log pages are asked', (tester) async {
      final harness = await _start(tester, _events);

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(harness.server.reads, {'log': 2});
      await harness.stop(tester);
    });
  });

  group('reached from the status page', () {
    testWidgets('three links of 48 dp open the three pages', (tester) async {
      final harness = await StatusHarness.start(tester);
      seedSystem(harness);
      final router = await harness.pumpRouted(tester);

      for (final (label, title, type) in [
        ('Scheduled tasks', 'Scheduled', TasksScreen),
        ('Updates', 'Version', UpdatesScreen),
        ('Events', 'Warnings and errors', EventsScreen),
      ]) {
        final link = find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate(
            (widget) => widget is ButtonStyleButton,
          ),
        );
        expect(tester.getSize(link).height, greaterThanOrEqualTo(48));
        await tester.tap(link);
        await tester.pumpAndSettle();

        expect(find.byType(StatusScreen), findsNothing, reason: label);
        expect(
          find.byWidgetPredicate((widget) => widget.runtimeType == type),
          findsOneWidget,
          reason: label,
        );
        expect(find.text(title), findsWidgets, reason: label);

        router.pop();
        await tester.pumpAndSettle();
      }
      await harness.stop(tester);
    });
  });

  for (final (name, screen, minimum) in [
    ('scheduled tasks', _tasks, 'Rss Sync'),
    ('updates', _updates, 'Update on the server'),
    ('events', _events, 'Event number 12 happened'),
  ]) {
    for (final width in [320.0, 400.0]) {
      for (final trueBlack in [false, true]) {
        testWidgets('$name is accessible at ${width.round()} dp and 200% text'
            '${trueBlack ? ', in true black' : ''}', (tester) async {
          final semantics = tester.ensureSemantics();
          final harness = await _start(
            tester,
            screen,
            size: Size(width, 640),
            textScale: 2,
            trueBlack: trueBlack,
          );

          expect(tester.takeException(), isNull);
          expect(find.text(minimum), findsWidgets);
          if (name == 'events') {
            expectChipLabelsFit([
              'Warnings and errors',
              'Errors only',
              'Everything',
            ]);
          }
          await expectAccessibleThroughout(tester, pages: 160);
          semantics.dispose();
          await harness.stop(tester);
        });
      }
    }
  }
}

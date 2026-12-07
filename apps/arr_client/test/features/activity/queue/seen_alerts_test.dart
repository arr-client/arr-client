library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../../app/support.dart';
import '../history/support.dart';
import 'support.dart';

class _Module extends FakeModule {
  _Module()
    : super('films', offers: {CapabilityKind.queue, CapabilityKind.history});

  final queue = FakeQueue();

  final history = FakeActivity();

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (QueueProvider) => queue,
      const (HistoryProvider) => history,
      _ => null,
    };
    return found as T?;
  }
}

QueueItem _stuck(int id, {QueueSeverity severity = QueueSeverity.warning}) =>
    entry(
      id,
      'Stuck $id',
      severity: severity,
      trackedState: TrackedState.importBlocked,
    );

void main() {
  late _Module module;
  late TestApp app;

  Future<void> start(
    WidgetTester tester, {
    Size size = const Size(400, 900),
  }) async {
    useScreen(tester, size);
    module = _Module();
    app = await TestApp.start(tester, modules: [module]);
    await app.add(module, 'Cellar');
  }

  Future<void> open(WidgetTester tester) async {
    await app.pump(tester);
    await go(tester, 'Activity');
  }

  Finder badge() => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.byType(Badge),
  );

  Finder badgeCount(String count) =>
      find.descendant(of: badge(), matching: find.text(count));

  Future<void> later(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await step(tester);
  }

  group('the badge on Activity', () {
    testWidgets('stays on Queue, History, Home and the blocklist', (
      tester,
    ) async {
      await start(tester);
      module.queue.items = [
        _stuck(1),
        _stuck(2, severity: QueueSeverity.error),
      ];
      await open(tester);
      expect(badgeCount('2'), findsOneWidget);

      await tester.tap(find.widgetWithText(Tab, 'History'));
      await step(tester);
      await later(tester);
      await later(tester);
      expect(badgeCount('2'), findsOneWidget);

      await tester.tap(find.widgetWithText(Tab, 'Queue'));
      await step(tester);
      expect(badgeCount('2'), findsOneWidget);

      await tester.tap(find.widgetWithText(Tab, 'History'));
      await step(tester);
      await go(tester, 'Home');
      await later(tester);
      expect(badgeCount('2'), findsOneWidget);

      await openBlocklist(tester);
      await later(tester);
      expect(badgeCount('2'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('follows the queue while History is open', (tester) async {
      await start(tester);
      module.queue.items = [_stuck(1)];
      await open(tester);
      await tester.tap(find.widgetWithText(Tab, 'History'));
      await step(tester);
      expect(badgeCount('1'), findsOneWidget);

      module.queue.items = [_stuck(1), _stuck(2)];
      await later(tester);
      expect(badgeCount('2'), findsOneWidget);

      module.queue.items = [];
      await later(tester);
      expect(badge(), findsNothing);
      await app.stop(tester);
    });

    testWidgets('keeps its spoken label with the counts on History', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await start(tester);
      module.queue.items = [
        _stuck(1),
        _stuck(2, severity: QueueSeverity.error),
      ];
      await open(tester);
      await tester.tap(find.widgetWithText(Tab, 'History'));
      await step(tester);
      await later(tester);

      expect(
        find.bySemanticsLabel(
          RegExp('2 queue entries need attention, 1 of them is an error'),
        ),
        findsOneWidget,
      );
      semantics.dispose();
      await app.stop(tester);
    });
  });

  group('marking the alerts as seen', () {
    Future<void> markAll(WidgetTester tester) async {
      final button = find.text('Mark all as seen');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await step(tester);
      await confirm(tester, 'Mark all as seen');
    }

    testWidgets('says what it does, and that it stays on this device', (
      tester,
    ) async {
      await start(tester);
      module.queue.items = [_stuck(1)];
      await open(tester);

      expect(find.text('1 queue entry needs attention'), findsOneWidget);
      expect(find.text('Show again'), findsNothing);
      await tester.tap(find.text('Mark all as seen'));
      await step(tester);

      expect(find.text('Mark all as seen?'), findsOneWidget);
      expect(
        find.textContaining('only hides the count on this device'),
        findsOneWidget,
      );
      expect(
        find.textContaining('nothing is sent to your servers'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await step(tester);
      expect(badgeCount('1'), findsOneWidget);
      expect(find.text('Show again'), findsNothing);
      final profile = app.services.registry.scope!.profileId;
      expect(await app.services.preferences.seenAlerts(profile), isEmpty);
      await app.stop(tester);
    });

    testWidgets('hides the badge, keeps the entries and writes nothing', (
      tester,
    ) async {
      await start(tester);
      module.queue.items = [
        _stuck(1),
        _stuck(2, severity: QueueSeverity.error),
      ];
      await open(tester);

      await markAll(tester);

      expect(badge(), findsNothing);
      expect(find.text('Stuck 1'), findsOneWidget);
      expect(find.text('Stuck 2'), findsOneWidget);
      expect(
        find.text('2 entries marked as seen on this device'),
        findsOneWidget,
      );
      expect(find.text('Mark all as seen'), findsNothing);
      expect(module.queue.writes, isEmpty);
      expect(module.history.writes, isEmpty);

      await tester.tap(find.widgetWithText(Tab, 'History'));
      await step(tester);
      await later(tester);
      expect(badge(), findsNothing);
      await go(tester, 'Home');
      expect(badge(), findsNothing);
      await app.stop(tester);
    });

    testWidgets('is saved for the profile', (tester) async {
      await start(tester);
      module.queue.items = [_stuck(1)];
      await open(tester);

      await markAll(tester);

      final profile = app.services.registry.scope!.profileId;
      expect(await app.services.preferences.seenAlerts(profile), hasLength(1));
      await app.stop(tester);
    });

    testWidgets('counts a new problem again and keeps the rest hidden', (
      tester,
    ) async {
      await start(tester);
      module.queue.items = [_stuck(1)];
      await open(tester);
      await markAll(tester);
      expect(badge(), findsNothing);

      module.queue.items = [
        _stuck(1),
        _stuck(2, severity: QueueSeverity.error),
      ];
      await later(tester);

      expect(badgeCount('1'), findsOneWidget);
      expect(find.text('1 queue entry needs attention'), findsOneWidget);
      expect(
        find.text('1 entry marked as seen on this device'),
        findsOneWidget,
      );
      await app.stop(tester);
    });

    testWidgets('counts an entry again when its state changes', (tester) async {
      await start(tester);
      module.queue.items = [_stuck(1)];
      await open(tester);
      await markAll(tester);

      module.queue.items = [_stuck(1, severity: QueueSeverity.error)];
      await later(tester);

      expect(badgeCount('1'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('forgets an entry that left, so that it counts if it returns', (
      tester,
    ) async {
      await start(tester);
      module.queue.items = [_stuck(1)];
      await open(tester);
      await markAll(tester);

      module.queue.items = [];
      await later(tester);
      module.queue.items = [_stuck(1)];
      await later(tester);

      expect(badgeCount('1'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('can be undone with Show again', (tester) async {
      await start(tester);
      module.queue.items = [_stuck(1)];
      await open(tester);

      await markAll(tester);
      expect(badge(), findsNothing);
      await tester.tap(find.widgetWithText(TextButton, 'Show again'));
      await step(tester);

      expect(badgeCount('1'), findsOneWidget);
      expect(find.text('Show again'), findsNothing);
      final profile = app.services.registry.scope!.profileId;
      expect(await app.services.preferences.seenAlerts(profile), isEmpty);
      await app.stop(tester);
    });

    testWidgets('is offered only while something needs attention', (
      tester,
    ) async {
      await start(tester);
      module.queue.items = [entry(1, 'Fine')];
      await open(tester);

      expect(find.text('Mark all as seen'), findsNothing);
      expect(find.textContaining('nothing is sent'), findsNothing);
      await app.stop(tester);
    });

    for (final trueBlack in [false, true]) {
      testWidgets('is accessible at 200% text on 320 dp'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final semantics = tester.ensureSemantics();
        await start(tester, size: const Size(320, 568));
        if (trueBlack) {
          await app.services.preferences.setThemeMode(AppThemeMode.dark);
          await app.services.preferences.setTrueBlack(true);
        }
        module.queue.items = [
          _stuck(1),
          _stuck(2, severity: QueueSeverity.error),
        ];
        await open(tester);

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);

        await markAll(tester);
        module.queue.items = [
          _stuck(1),
          _stuck(2, severity: QueueSeverity.error),
          _stuck(3),
        ];
        await later(tester);
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
        semantics.dispose();
        await app.stop(tester);
      });
    }
  });
}

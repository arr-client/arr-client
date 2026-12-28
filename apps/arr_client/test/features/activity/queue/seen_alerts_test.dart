library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../../app/support.dart';
import '../history/support.dart';
import 'support.dart';

class _Module extends FakeModule {
  _Module({bool controlled = true})
    : queue = controlled ? ControlledQueue() : FakeQueue(),
      super('films', offers: {CapabilityKind.queue, CapabilityKind.history});

  final FakeQueue queue;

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
    Size size = const Size(400, 1800),
    bool controlled = true,
  }) async {
    useScreen(tester, size);
    module = _Module(controlled: controlled);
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

  Finder chip(String label) => find.widgetWithText(FilterChip, label);

  Finder seenRow() => find.widgetWithText(TextButton, 'Mark these as seen');

  Future<void> openFilters(WidgetTester tester) async {
    await tester.tap(moreButton);
    await step(tester);
    await tester.tap(find.textContaining('Filters:'));
    await step(tester);
  }

  Future<void> expectFilters(WidgetTester tester, String shown) async {
    await tester.tap(moreButton);
    await step(tester);
    expect(find.text('Filters: $shown'), findsOneWidget);
    await tester.tap(moreButton);
    await step(tester);
  }

  Future<void> later(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await step(tester);
  }

  Future<void> lookAt(WidgetTester tester, String label) async {
    await tester.ensureVisible(chip(label));
    await tester.pump();
    await tester.tap(chip(label));
    await step(tester);
  }

  group('the Activity entry and the queue', () {
    testWidgets('have no badge and no alerts box on any page', (tester) async {
      await start(tester);
      module.queue.items = [
        _stuck(1),
        _stuck(2, severity: QueueSeverity.error),
      ];
      await open(tester);

      expect(badge(), findsNothing);
      expect(find.text('2 queue entries need attention'), findsNothing);
      expect(find.byIcon(Icons.notification_important_outlined), findsNothing);

      await tester.tap(find.widgetWithText(Tab, 'History'));
      await step(tester);
      await later(tester);
      expect(badge(), findsNothing);

      await go(tester, 'Home');
      await later(tester);
      expect(badge(), findsNothing);

      await openBlocklist(tester);
      await later(tester);
      expect(badge(), findsNothing);
      await app.stop(tester);
    });

    testWidgets('say nothing to a screen reader about alerts', (tester) async {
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
        find.bySemanticsLabel(RegExp('queue entries need attention')),
        findsNothing,
      );
      semantics.dispose();
      await app.stop(tester);
    });
  });

  group('the Needs a look chip', () {
    testWidgets('is the first of the row and counts what needs a look', (
      tester,
    ) async {
      await start(tester);
      module.queue.items = [
        _stuck(1),
        _stuck(2, severity: QueueSeverity.error),
        entry(3, 'Fine'),
      ];
      await open(tester);

      expect(chip('Needs a look: 2'), findsOneWidget);
      final chipLeft = tester.getTopLeft(chip('Needs a look: 2'));
      final moreLeft = tester.getTopLeft(moreButton);
      expect(
        chipLeft.dy < moreLeft.dy || chipLeft.dx < moreLeft.dx,
        isTrue,
        reason: 'the chip comes before the More button',
      );
      expect(seenRow(), findsNothing);
      await app.stop(tester);
    });

    testWidgets('has a count equal to the list it opens', (tester) async {
      await start(tester);
      module.queue.items = [
        _stuck(1),
        _stuck(2, severity: QueueSeverity.error),
        _stuck(3),
        entry(4, 'Fine'),
        entry(5, 'Also fine'),
      ];
      await open(tester);

      expect(find.textContaining('Stuck'), findsNWidgets(3));
      expect(find.text('Fine'), findsOneWidget);
      await lookAt(tester, 'Needs a look: 3');

      expect(find.textContaining('Stuck'), findsNWidgets(3));
      expect(find.text('Fine'), findsNothing);
      expect(find.text('Also fine'), findsNothing);
      expect(chip('Needs a look: 3'), findsOneWidget);
      expect(
        tester.widget<FilterChip>(chip('Needs a look: 3')).selected,
        isTrue,
      );
      await app.stop(tester);
    });

    testWidgets('applies the Warning filter that the filter sheet has', (
      tester,
    ) async {
      await start(tester);
      module.queue.items = [_stuck(1), entry(2, 'Fine')];
      await open(tester);

      await lookAt(tester, 'Needs a look: 1');
      await openFilters(tester);

      expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, 'Warning'))
            .selected,
        isTrue,
      );
      await app.stop(tester);
    });

    testWidgets('turning it off clears a Warning set in the sheet with another '
        'status', (tester) async {
      await start(tester);
      module.queue.items = [
        entry(1, 'Moving'),
        entry(2, 'Stopped', status: QueueStatus.paused),
        _stuck(3),
      ];
      await open(tester);
      await openFilters(tester);
      for (final label in ['Warning', 'Paused']) {
        final option = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text(label),
        );
        await tester.ensureVisible(option);
        await step(tester);
        await tester.tap(option);
        await step(tester);
      }
      final show = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.textContaining('Show'),
      );
      await tester.ensureVisible(show);
      await step(tester);
      await tester.tap(show);
      await step(tester);
      expect(find.text('Moving'), findsNothing);

      await lookAt(tester, 'Needs a look: 1');

      expect(find.text('Moving'), findsOneWidget);
      expect(find.text('Stopped'), findsOneWidget);
      expect(find.text('Stuck 3'), findsOneWidget);
      await expectFilters(tester, 'none in use');
      await app.stop(tester);
    });

    testWidgets('works for a service without sort and filter controls', (
      tester,
    ) async {
      await start(tester, controlled: false);
      module.queue.items = [
        _stuck(1),
        _stuck(2, severity: QueueSeverity.error),
        entry(3, 'Fine'),
      ];
      await open(tester);

      await tester.tap(moreButton);
      await step(tester);
      expect(find.textContaining('Filters'), findsNothing);
      expect(find.textContaining('Sort:'), findsNothing);
      await tester.tap(moreButton);
      await step(tester);
      expect(find.text('Fine'), findsOneWidget);
      await lookAt(tester, 'Needs a look: 2');
      expect(find.text('Fine'), findsNothing);
      expect(find.textContaining('Stuck'), findsNWidgets(2));
      expect(seenRow(), findsOneWidget);
      await lookAt(tester, 'Needs a look: 2');
      expect(find.text('Fine'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets(
      'says that nothing needs a look, for a service without controls, '
      'when the filter is on and nothing is left',
      (tester) async {
        await start(tester, controlled: false);
        module.queue.items = [_stuck(1), entry(2, 'Fine')];
        await open(tester);
        await lookAt(tester, 'Needs a look: 1');
        expect(find.text('Nothing needs a look.'), findsNothing);

        module.queue.items = [entry(2, 'Fine')];
        await later(tester);

        expect(find.text('Nothing needs a look.'), findsOneWidget);
        expect(find.text('Fine'), findsNothing);
        expect(chip('Needs a look: 0'), findsOneWidget);
        await lookAt(tester, 'Needs a look: 0');
        expect(find.text('Nothing needs a look.'), findsNothing);
        expect(find.text('Fine'), findsOneWidget);
        await app.stop(tester);
      },
    );

    testWidgets('turning it on replaces the status filters and turning it off '
        'clears them, so the list is the whole queue again', (tester) async {
      await start(tester);
      module.queue.items = [
        entry(1, 'Moving'),
        entry(2, 'Stopped one', status: QueueStatus.paused),
        entry(3, 'Stopped two', status: QueueStatus.paused),
        _stuck(4),
      ];
      await open(tester);

      await openFilters(tester);
      final paused = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Paused'),
      );
      await tester.ensureVisible(paused);
      await step(tester);
      await tester.tap(paused);
      await step(tester);
      final show = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Show 2 entries'),
      );
      await tester.ensureVisible(show);
      await step(tester);
      await tester.tap(show);
      await step(tester);
      expect(find.text('Moving'), findsNothing);
      expect(find.text('Stopped one'), findsOneWidget);

      await lookAt(tester, 'Needs a look: 1');
      expect(find.text('Stopped one'), findsNothing);
      expect(find.text('Stuck 4'), findsOneWidget);
      await expectFilters(tester, '1 in use');

      await lookAt(tester, 'Needs a look: 1');
      await expectFilters(tester, 'none in use');
      expect(find.text('Moving'), findsOneWidget);
      expect(find.text('Stopped one'), findsOneWidget);
      expect(find.text('Stopped two'), findsOneWidget);
      expect(find.text('Stuck 4'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('is not there for a service without controls while nothing '
        'needs a look', (tester) async {
      await start(tester, controlled: false);
      module.queue.items = [entry(1, 'Fine')];
      await open(tester);

      expect(find.textContaining('Needs a look'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('turns the filter off when tapped again', (tester) async {
      await start(tester);
      module.queue.items = [_stuck(1), entry(2, 'Fine')];
      await open(tester);

      await lookAt(tester, 'Needs a look: 1');
      expect(find.text('Fine'), findsNothing);
      await lookAt(tester, 'Needs a look: 1');

      expect(find.text('Fine'), findsOneWidget);
      expect(find.text('Stuck 1'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('is not there while nothing needs a look', (tester) async {
      await start(tester);
      module.queue.items = [entry(1, 'Fine')];
      await open(tester);

      expect(find.textContaining('Needs a look'), findsNothing);
      expect(seenRow(), findsNothing);
      await app.stop(tester);
    });

    testWidgets('follows the queue', (tester) async {
      await start(tester);
      module.queue.items = [_stuck(1)];
      await open(tester);
      expect(chip('Needs a look: 1'), findsOneWidget);

      module.queue.items = [_stuck(1), _stuck(2)];
      await later(tester);
      expect(chip('Needs a look: 2'), findsOneWidget);

      module.queue.items = [entry(3, 'Fine')];
      await later(tester);
      expect(find.textContaining('Needs a look'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('is read as one filter with its count and state', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await start(tester);
      module.queue.items = [_stuck(1), _stuck(2)];
      await open(tester);

      expect(
        find.bySemanticsLabel(RegExp('Needs a look, 2 downloads')),
        findsOneWidget,
      );
      expect(
        tester.widget<FilterChip>(chip('Needs a look: 2')).selected,
        isFalse,
      );
      await lookAt(tester, 'Needs a look: 2');
      expect(
        tester.widget<FilterChip>(chip('Needs a look: 2')).selected,
        isTrue,
      );
      semantics.dispose();
      await app.stop(tester);
    });
  });

  group('marking what needs a look as seen', () {
    Future<void> markAll(WidgetTester tester) async {
      await lookAt(tester, 'Needs a look: 2');
      await tester.tap(seenRow());
      await step(tester);
      await confirm(tester, 'Mark all as seen');
    }

    testWidgets('is offered only while the filter is on', (tester) async {
      await start(tester);
      module.queue.items = [_stuck(1)];
      await open(tester);

      expect(seenRow(), findsNothing);
      await lookAt(tester, 'Needs a look: 1');
      expect(seenRow(), findsOneWidget);
      await lookAt(tester, 'Needs a look: 1');
      expect(seenRow(), findsNothing);
      await app.stop(tester);
    });

    testWidgets('says what it does, and that it stays on this device', (
      tester,
    ) async {
      await start(tester);
      module.queue.items = [_stuck(1)];
      await open(tester);
      await lookAt(tester, 'Needs a look: 1');

      expect(find.textContaining('Show'), findsNothing);
      await tester.tap(seenRow());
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
      expect(chip('Needs a look: 1'), findsOneWidget);
      expect(find.textContaining('seen again'), findsNothing);
      final profile = app.services.registry.scope!.profileId;
      expect(await app.services.preferences.seenAlerts(profile), isEmpty);
      await app.stop(tester);
    });

    testWidgets('empties the count, keeps the entries and writes nothing', (
      tester,
    ) async {
      await start(tester);
      module.queue.items = [
        _stuck(1),
        _stuck(2, severity: QueueSeverity.error),
      ];
      await open(tester);

      await markAll(tester);

      expect(chip('Needs a look: 0'), findsOneWidget);
      expect(find.text('Stuck 1'), findsOneWidget);
      expect(find.text('Stuck 2'), findsOneWidget);
      expect(find.text('Show 2 seen again'), findsOneWidget);
      expect(seenRow(), findsNothing);
      expect(module.queue.writes, isEmpty);
      expect(module.history.writes, isEmpty);
      expect(badge(), findsNothing);
      await app.stop(tester);
    });

    testWidgets('is saved for the profile', (tester) async {
      await start(tester);
      module.queue.items = [_stuck(1), _stuck(2)];
      await open(tester);

      await markAll(tester);

      final profile = app.services.registry.scope!.profileId;
      expect(await app.services.preferences.seenAlerts(profile), hasLength(2));
      await app.stop(tester);
    });

    testWidgets('counts a new problem again and keeps the rest hidden', (
      tester,
    ) async {
      await start(tester);
      module.queue.items = [_stuck(1), _stuck(2)];
      await open(tester);
      await markAll(tester);

      module.queue.items = [
        _stuck(1),
        _stuck(2),
        _stuck(3, severity: QueueSeverity.error),
      ];
      await later(tester);

      expect(chip('Needs a look: 1'), findsOneWidget);
      expect(find.text('Show 2 seen again'), findsOneWidget);
      expect(find.text('Mark these as seen'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('counts an entry again when its state changes', (tester) async {
      await start(tester);
      module.queue.items = [_stuck(1), _stuck(2)];
      await open(tester);
      await markAll(tester);

      module.queue.items = [
        _stuck(1, severity: QueueSeverity.error),
        _stuck(2),
      ];
      await later(tester);

      expect(chip('Needs a look: 1'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('forgets an entry that left, so that it counts if it returns', (
      tester,
    ) async {
      await start(tester);
      module.queue.items = [_stuck(1), _stuck(2)];
      await open(tester);
      await markAll(tester);

      module.queue.items = [entry(3, 'Fine')];
      await later(tester);
      module.queue.items = [_stuck(1), _stuck(2)];
      await later(tester);

      expect(chip('Needs a look: 2'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('can be undone with Show again', (tester) async {
      await start(tester);
      module.queue.items = [_stuck(1), _stuck(2)];
      await open(tester);

      await markAll(tester);
      expect(chip('Needs a look: 0'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Show 2 seen again'));
      await step(tester);

      expect(chip('Needs a look: 2'), findsOneWidget);
      expect(find.textContaining('seen again'), findsNothing);
      expect(find.text('Mark these as seen'), findsOneWidget);
      final profile = app.services.registry.scope!.profileId;
      expect(await app.services.preferences.seenAlerts(profile), isEmpty);
      await app.stop(tester);
    });

    testWidgets('keeps the chip while everything is marked, so it can be '
        'undone', (tester) async {
      await start(tester);
      module.queue.items = [_stuck(1), _stuck(2)];
      await open(tester);
      await markAll(tester);
      await lookAt(tester, 'Needs a look: 0');

      expect(chip('Needs a look: 0'), findsOneWidget);
      expect(find.text('Show 2 seen again'), findsNothing);
      expect(find.text('Fine'), findsNothing);
      await app.stop(tester);
    });
  });

  group('at 320 dp', () {
    for (final scale in [for (var step = 4; step <= 12; step++) step / 4]) {
      testWidgets('the chip and the row fit and read at ${scale * 100}% text', (
        tester,
      ) async {
        useTextScale(tester, scale);
        final semantics = tester.ensureSemantics();
        await start(tester, size: const Size(narrowWidth, 640));
        module.queue.items = [
          _stuck(1),
          _stuck(2, severity: QueueSeverity.error),
          _stuck(3),
        ];
        await open(tester);
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester);

        await lookAt(tester, 'Needs a look: 3');
        expect(
          tester.widget<FilterChip>(chip('Needs a look: 3')).selected,
          isTrue,
        );
        final list = find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(seenRow(), 100, scrollable: list);
        expect(seenRow(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester);

        await tester.scrollUntilVisible(seenRow(), 100, scrollable: list);
        await tester.tap(seenRow());
        await step(tester);
        await confirm(tester, 'Mark all as seen');
        expect(find.text('Show 3 seen again'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester);
        semantics.dispose();
        await app.stop(tester);
      });
    }
  });
}

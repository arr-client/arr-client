library;

import 'package:arr_client/features/home/service_page.dart';
import 'package:arr_client/features/status/events_screen.dart';
import 'package:arr_client/features/status/status_screen.dart';
import 'package:arr_client/features/status/tasks_screen.dart';
import 'package:arr_client/features/status/updates_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../status/support.dart';
import '../status/system_support.dart';
import 'support.dart' show openServiceDetails;

Finder _row() => find.widgetWithText(ListTile, 'Status');

ServicePage _page(String id) => ServicePage(instanceId: id);

Finder _link(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);

void main() {
  testWidgets('a movie service lists Status among its shortcuts', (
    tester,
  ) async {
    final harness = await StatusHarness.start(
      tester,
      size: const Size(400, 1400),
      movies: true,
    );
    seedStatus(harness);
    await harness.pumpRouted(tester, home: _page);

    expect(_row(), findsOneWidget);
    expect(tester.getSize(_row()).height, greaterThanOrEqualTo(48));
    expect(find.byIcon(Icons.monitor_heart_outlined), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('the row opens the status page and from it the three more', (
    tester,
  ) async {
    final harness = await StatusHarness.start(
      tester,
      size: const Size(400, 4000),
      movies: true,
    );
    seedSystem(harness);
    final router = await harness.pumpRouted(tester, home: _page);

    await tester.ensureVisible(_row());
    await tester.pumpAndSettle();
    await tester.tap(_row());
    await tester.pumpAndSettle();

    expect(find.byType(StatusScreen), findsOneWidget);
    expect(find.text('Movies'), findsWidgets);
    expect(find.text('About'), findsOneWidget);
    expect(harness.server.reads['status'], 1);

    for (final (label, type) in [
      ('Scheduled tasks', TasksScreen),
      ('Updates', UpdatesScreen),
      ('Events', EventsScreen),
    ]) {
      await tester.tap(_link(label));
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate((widget) => widget.runtimeType == type),
        findsOneWidget,
        reason: label,
      );
      router.pop();
      await tester.pumpAndSettle();
    }
    await harness.stop(tester);
  });

  testWidgets('a service that offers only plain health has no such row', (
    tester,
  ) async {
    final harness = await StatusHarness.start(
      tester,
      size: const Size(400, 1400),
      plain: true,
      movies: true,
    );
    await harness.pumpRouted(tester, home: _page);

    expect(find.byType(ServicePage), findsOneWidget);
    expect(_row(), findsNothing);
    expect(harness.server.reads, isEmpty);
    await harness.stop(tester);
  });

  testWidgets('a series dashboard keeps its button and gets no such row', (
    tester,
  ) async {
    final harness = await StatusHarness.start(
      tester,
      size: const Size(400, 4000),
      dashboard: true,
    );
    seedStatus(harness);
    await harness.pumpRouted(tester, home: _page);
    await openServiceDetails(tester);

    expect(find.byType(ServicePage), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Status'), findsOneWidget);
    expect(_row(), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('every page of a movie service says an empty list in words', (
    tester,
  ) async {
    final harness = await StatusHarness.start(
      tester,
      size: const Size(400, 1400),
      movies: true,
    );
    final router = await harness.pumpRouted(tester, home: _page);
    router.go('/services/${harness.id}/status/tasks');
    await tester.pumpAndSettle();
    expect(find.byType(TasksScreen), findsOneWidget);
    expect(find.text('The server reports no scheduled tasks.'), findsOneWidget);

    router.go('/services/${harness.id}/status/updates');
    await tester.pumpAndSettle();
    expect(find.byType(UpdatesScreen), findsOneWidget);
    expect(find.text('The server lists no versions.'), findsOneWidget);

    router.go('/services/${harness.id}/status/events');
    await tester.pumpAndSettle();
    expect(find.byType(EventsScreen), findsOneWidget);
    expect(find.text('No events at this level.'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('a failing read on a movie service has a retry', (tester) async {
    final harness = await StatusHarness.start(
      tester,
      size: const Size(400, 1400),
      movies: true,
    );
    seedSystem(harness);
    harness.server.failures['task'] = const Unreachable();
    final router = await harness.pumpRouted(tester, home: _page);
    router.go('/services/${harness.id}/status/tasks');
    await tester.pumpAndSettle();

    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Backup'), findsNothing);
    harness.server.failures.remove('task');
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Backup'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    await harness.stop(tester);
  });

  for (final width in [320.0, 400.0]) {
    for (final trueBlack in [false, true]) {
      testWidgets('the page and the row are accessible at ${width.round()} dp '
          'and 200% text${trueBlack ? ', in true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = await StatusHarness.start(
          tester,
          size: Size(width, 640),
          movies: true,
        );
        seedStatus(harness);
        await harness.pump(
          tester,
          textScale: 2,
          trueBlack: trueBlack,
          screen: _page,
        );

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, pages: 160);
        semantics.dispose();
        await harness.stop(tester);
      });
    }
  }
}

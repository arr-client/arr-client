library;

import 'package:arr_client/features/home/service_page.dart';
import 'package:arr_client/features/status/events_screen.dart';
import 'package:arr_client/features/status/status_screen.dart';
import 'package:arr_client/features/status/tasks_screen.dart';
import 'package:arr_client/features/status/updates_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../status/support.dart';
import '../status/system_support.dart';

Finder _row() => find.widgetWithText(ListTile, 'Status');

ServicePage _page(String id) => ServicePage(instanceId: id);

Finder _link(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);

void main() {
  testWidgets('a music service lists Status among its shortcuts', (
    tester,
  ) async {
    final harness = await StatusHarness.start(
      tester,
      size: const Size(400, 1400),
      music: true,
    );
    seedStatus(harness);
    await harness.pumpRouted(tester, home: _page);

    expect(_row(), findsOneWidget);
    expect(tester.getSize(_row()).height, greaterThanOrEqualTo(48));
    expect(find.byIcon(Icons.monitor_heart_outlined), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Status')), findsWidgets);
    await harness.stop(tester);
  });

  testWidgets('the row opens the status page and from it the three more', (
    tester,
  ) async {
    final harness = await StatusHarness.start(
      tester,
      size: const Size(400, 4000),
      music: true,
    );
    seedSystem(harness);
    final router = await harness.pumpRouted(tester, home: _page);

    await tester.ensureVisible(_row());
    await tester.pumpAndSettle();
    await tester.tap(_row());
    await tester.pumpAndSettle();

    expect(find.byType(StatusScreen), findsOneWidget);
    expect(find.text('Music'), findsWidgets);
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

  testWidgets('a music service that offers only plain health has no row', (
    tester,
  ) async {
    final harness = await StatusHarness.start(
      tester,
      size: const Size(400, 1400),
      plain: true,
      music: true,
    );
    await harness.pumpRouted(tester, home: _page);

    expect(find.byType(ServicePage), findsOneWidget);
    expect(_row(), findsNothing);
    expect(harness.server.reads, isEmpty);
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
          music: true,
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

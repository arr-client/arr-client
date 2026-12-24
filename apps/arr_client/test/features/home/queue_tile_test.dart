library;

import 'package:arr_client/features/activity/queue/queue_view_controller.dart';
import 'package:arr_client/features/activity/queue/seen_alerts_controller.dart';
import 'package:arr_client/features/home/service_tiles.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../text_fits.dart';
import '../activity/queue/support.dart' show entry;
import 'support.dart';

final _noon = DateTime(2026, 11, 26, 12);

List<QueueItem> _mixed() => [
  entry(1, 'Moving'),
  entry(2, 'Moving too'),
  entry(3, 'Paused', status: QueueStatus.paused),
  entry(4, 'Queued', status: QueueStatus.queued),
  entry(5, 'Failed', trackedState: TrackedState.failed),
  entry(6, 'Blocked', trackedState: TrackedState.importBlocked),
  entry(
    7,
    'Warned',
    status: QueueStatus.warning,
    severity: QueueSeverity.warning,
    messages: ['Stalled'],
  ),
];

String _where(WidgetTester tester) {
  final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
  final router = app.routerConfig! as GoRouter;
  return router.routerDelegate.currentConfiguration.uri.toString();
}

Finder _in(String id, Finder inner) =>
    find.descendant(of: find.byKey(ValueKey(id)), matching: inner);

void main() {
  testWidgets('says only how many are downloading, and nothing of trouble', (
    tester,
  ) async {
    final home = await HomeHarness.start(
      tester,
      now: _noon,
      size: const Size(400, 1600),
    );
    home.server('Films').queue.items = _mixed();
    await home.pump(tester, overview: false);
    final films = home.ids['Films']!;

    expect(_in(films, find.text('2 downloading')), findsOneWidget);
    expect(_in(films, find.textContaining('attention')), findsNothing);
    expect(_in(films, find.textContaining('waiting')), findsNothing);
    expect(_in(films, find.textContaining('marked as seen')), findsNothing);
    expect(_in(films, find.byIcon(Icons.downloading)), findsNothing);
    expect(_in(films, find.byIcon(Icons.error_outline)), findsNothing);
    expect(_in(films, find.byIcon(Icons.warning_amber_outlined)), findsNothing);
    expect(_in(films, find.byIcon(Icons.schedule)), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a queue of failed entries leaves the tile as quiet as an '
      'empty one', (tester) async {
    final home = await HomeHarness.start(
      tester,
      now: _noon,
      size: const Size(400, 1600),
    );
    home.server('Films').queue.items = [
      for (var id = 1; id <= 5; id++)
        entry(id, 'Failed $id', trackedState: TrackedState.failed),
    ];
    await home.pump(tester, overview: false);
    final films = home.ids['Films']!;

    expect(_in(films, find.textContaining('downloading')), findsNothing);
    expect(_in(films, find.textContaining('need')), findsNothing);
    await home.stop(tester);
  });

  testWidgets('each tile shows the downloads of its own instance', (
    tester,
  ) async {
    final home = await HomeHarness.start(
      tester,
      now: _noon,
      size: const Size(400, 1600),
    );
    home.server('Films').queue.items = [entry(1, 'One'), entry(2, 'Two')];
    home.server('Shows').queue.items = [
      entry(3, 'Bad', trackedState: TrackedState.failed),
    ];
    await home.pump(tester, overview: false);

    final films = home.ids['Films']!;
    final shows = home.ids['Shows']!;
    expect(_in(films, find.text('2 downloading')), findsOneWidget);
    expect(_in(shows, find.textContaining('downloading')), findsNothing);
    expect(_in(shows, find.textContaining('attention')), findsNothing);
    await home.stop(tester);
  });

  testWidgets('entries marked as seen change nothing on the tile', (
    tester,
  ) async {
    final home = await HomeHarness.start(
      tester,
      now: _noon,
      size: const Size(400, 1600),
    );
    home.server('Films').queue.items = _mixed();
    await home.pump(tester, overview: false);
    final films = home.ids['Films']!;
    final container = ProviderScope.containerOf(
      tester.element(find.byKey(ValueKey(films))),
    );
    await container
        .read(seenAlertsProvider.notifier)
        .markAll(QueueAlerts.marksOf({films: _mixed()}));
    await tester.pumpAndSettle();

    expect(_in(films, find.textContaining('marked as seen')), findsNothing);
    expect(_in(films, find.text('2 downloading')), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('the label says the downloads and no trouble', (tester) async {
    final semantics = tester.ensureSemantics();
    final home = await HomeHarness.start(
      tester,
      now: _noon,
      size: const Size(400, 1600),
    );
    home.server('Films').queue.items = _mixed();
    await home.pump(tester, overview: false);

    final label = tester
        .getSemantics(find.bySemanticsLabel(RegExp('2 downloading')))
        .label;
    expect(label, contains('2 downloading'));
    expect(label, isNot(contains('attention')));
    expect(label, isNot(contains('waiting')));
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('a tap on the tile does not apply the Warning filter', (
    tester,
  ) async {
    final home = await HomeHarness.start(
      tester,
      now: _noon,
      size: const Size(400, 1600),
    );
    home.server('Films').queue.items = _mixed();
    await home.pump(tester, overview: false);
    final films = home.ids['Films']!;

    await tester.tap(_in(films, find.text('2 downloading')));
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    expect(container.read(queueViewProvider).filter.statuses, isEmpty);
    expect(_where(tester), '/service/$films');
    await home.stop(tester);
  });

  testWidgets('an empty queue and a queue of paused entries leave the line '
      'out', (tester) async {
    final home = await HomeHarness.start(
      tester,
      now: _noon,
      size: const Size(400, 1600),
    );
    home.server('Films').queue.items = [];
    home.server('Shows').queue.items = [
      entry(1, 'Paused', status: QueueStatus.paused),
    ];
    await home.pump(tester, overview: false);

    expect(
      _in(home.ids['Films']!, find.textContaining('downloading')),
      findsNothing,
    );
    expect(
      _in(home.ids['Shows']!, find.textContaining('downloading')),
      findsNothing,
    );
    expect(
      _in(home.ids['Shows']!, find.textContaining('waiting')),
      findsNothing,
    );
    await home.stop(tester);
  });

  testWidgets('a tap on the tile opens the service', (tester) async {
    final home = await HomeHarness.start(
      tester,
      now: _noon,
      size: const Size(400, 1600),
    );
    home.server('Films').queue.items = _mixed();
    await home.pump(tester, overview: false);

    await tester.tap(
      find.descendant(
        of: find.byType(ServiceTile),
        matching: find.text('Films'),
      ),
    );
    await tester.pumpAndSettle();
    expect(_where(tester), '/service/${home.ids['Films']}');
    await home.stop(tester);
  });

  for (final scale in [2.0, 3.0]) {
    for (final trueBlack in [false, true]) {
      testWidgets('is accessible at 320 dp and ${(scale * 100).round()}% text'
          '${trueBlack ? ', true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        final home = await HomeHarness.start(
          tester,
          now: _noon,
          size: const Size(320, 640),
        );
        home.server('Films').queue.items = _mixed();
        await home.pump(
          tester,
          overview: false,
          textScale: scale,
          trueBlack: trueBlack,
        );

        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
          find.text('2 downloading'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expectTextFits(find.text('2 downloading'));
        await expectAccessibleThroughout(tester, pages: 200);
        semantics.dispose();
        await home.stop(tester);
      });
    }
  }
}

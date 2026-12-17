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
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import '../activity/queue/support.dart' show entry;
import 'support.dart';

final _noon = DateTime(2026, 11, 26, 12);

const _three =
    '3 need attention: some failed or are in error, tap to open the queue';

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
  testWidgets('splits the queue into downloading, attention and waiting', (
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
    expect(_in(films, find.text(_three)), findsOneWidget);
    expect(_in(films, find.text('2 waiting')), findsOneWidget);
    expect(_in(films, find.byIcon(Icons.downloading)), findsOneWidget);
    expect(_in(films, find.byIcon(Icons.error_outline)), findsWidgets);
    expect(_in(films, find.byIcon(Icons.schedule)), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a queue of failed entries never reads downloading', (
    tester,
  ) async {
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
    expect(
      _in(
        films,
        find.text(
          '5 need attention: some failed or are in error, tap to open the queue',
        ),
      ),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('a warning without an error is orange with a warning icon', (
    tester,
  ) async {
    final home = await HomeHarness.start(
      tester,
      now: _noon,
      size: const Size(400, 1600),
    );
    home.server('Films').queue.items = [
      entry(1, 'Blocked', trackedState: TrackedState.importBlocked),
    ];
    await home.pump(tester, overview: false);
    final films = home.ids['Films']!;

    expect(
      _in(films, find.text('1 needs attention, tap to open the queue')),
      findsOneWidget,
    );
    expect(_in(films, find.byIcon(Icons.warning_amber_outlined)), findsWidgets);
    final context = tester.element(find.byKey(ValueKey(films)));
    final orange = ItemStateColors.ofContext(context).needsAttention;
    final pill = tester.widget<DecoratedBox>(
      find
          .ancestor(
            of: _in(
              films,
              find.text('1 needs attention, tap to open the queue'),
            ),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect((pill.decoration as BoxDecoration).color, orange.container);
    await home.stop(tester);
  });

  testWidgets('each tile shows the counts of its own instance', (tester) async {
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
    expect(_in(films, find.textContaining('attention')), findsNothing);
    expect(_in(shows, find.textContaining('downloading')), findsNothing);
    expect(
      _in(
        shows,
        find.text(
          '1 needs attention: it failed or is in error, tap to open the queue',
        ),
      ),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('entries marked as seen are not counted and are said so', (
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

    expect(_in(films, find.textContaining('need attention')), findsNothing);
    expect(_in(films, find.text('3 marked as seen')), findsOneWidget);
    expect(_in(films, find.text('2 downloading')), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('the label lists the same counts in words', (tester) async {
    final semantics = tester.ensureSemantics();
    final home = await HomeHarness.start(
      tester,
      now: _noon,
      size: const Size(400, 1600),
    );
    home.server('Films').queue.items = _mixed();
    await home.pump(tester, overview: false);

    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('2 downloading'))).label,
      contains(
        '2 downloading, 3 need attention: some failed or are in error, '
        'tap to open the queue, 2 waiting',
      ),
    );
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('a tap on the pill opens the queue with the warning filter', (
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

    await tester.tap(_in(films, find.text(_three)));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    expect(container.read(queueViewProvider).filter.statuses, {
      QueueStatusFilter.warning,
    });
    expect(_where(tester), startsWith('/activity?tab=queue'));
    await home.stop(tester);
  });

  testWidgets('an empty queue and a zero count leave the line out', (
    tester,
  ) async {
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
    expect(_in(home.ids['Shows']!, find.text('1 waiting')), findsOneWidget);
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
          find.text('2 waiting'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expectTextFits(find.text('2 waiting'));
        await expectAccessibleThroughout(tester, pages: 200);
        semantics.dispose();
        await home.stop(tester);
      });
    }
  }
}

library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../../app/support.dart';
import '../../../text_fits.dart';
import 'support.dart';

const _mebi = 1024 * 1024;

void main() {
  late QueueModule queues;
  late ProgressModule clients;
  late TestApp app;

  Future<void> start(
    WidgetTester tester, {
    Size size = const Size(400, 800),
    double textScale = 1,
    bool withClient = true,
  }) async {
    useScreen(tester, size);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    queues = QueueModule();
    clients = ProgressModule();
    app = await TestApp.start(tester, modules: [queues, clients]);
    await app.add(queues, 'Films');
    if (withClient) await app.add(clients, 'Seedbox');
  }

  Future<void> open(WidgetTester tester) async {
    await app.pump(tester);
    await go(tester, 'Activity');
    await step(tester);
  }

  testWidgets('the Activity queue starts with the same totals line as Home', (
    tester,
  ) async {
    await start(tester);
    queues.of('Films').items = [
      entry(1, 'A film', downloadId: 'ABC'),
      entry(2, 'Another film', downloadId: 'DEF'),
      entry(3, 'Failed', trackedState: TrackedState.failed),
    ];
    clients.of('Seedbox').torrents = [
      torrent('abc', speed: 3 * _mebi, eta: const Duration(minutes: 7)),
      torrent('def', speed: _mebi, eta: const Duration(minutes: 12)),
    ];

    await open(tester);

    expect(find.text('2 downloading'), findsOneWidget);
    expect(
      find.text('4.0 MiB/s in all · first done in about 7 min'),
      findsOneWidget,
    );
    expect(find.text('1 needs attention'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('with no client the line has the count and no speed', (
    tester,
  ) async {
    await start(tester, withClient: false);
    queues.of('Films').items = [entry(1, 'A film', downloadId: 'ABC')];

    await open(tester);

    expect(find.text('1 downloading'), findsOneWidget);
    expect(find.textContaining('B/s'), findsNothing);
    expect(find.textContaining('in all'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('a long queue is still built lazily with the line above it', (
    tester,
  ) async {
    await start(tester);
    queues.of('Films').items = [
      for (var i = 1; i <= 300; i++)
        entry(i, 'Film number $i', downloadId: 'H$i'),
    ];
    clients.of('Seedbox').torrents = [
      for (var i = 1; i <= 300; i++) torrent('h$i', speed: 1024),
    ];

    await open(tester);

    expect(find.text('300 downloading'), findsOneWidget);
    final built = find.textContaining('Film number', skipOffstage: false);
    expect(built, findsWidgets);
    expect(tester.widgetList(built).length, lessThan(60));
    await app.stop(tester);
  });

  for (final scale in [1.0, 2.0, 3.0]) {
    testWidgets('fits 320 dp at ${(scale * 100).round()}% text', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await start(tester, size: const Size(320, 1600), textScale: scale);
      queues.of('Films').items = [
        entry(1, 'A film', downloadId: 'ABC'),
        entry(2, 'Failed', trackedState: TrackedState.failed),
      ];
      clients.of('Seedbox').torrents = [
        torrent('abc', speed: 4 * _mebi, eta: const Duration(minutes: 3)),
      ];

      await open(tester);

      expect(tester.takeException(), isNull);
      expectTextFits(find.textContaining('4.0 MiB/s in all'));
      expectTextFits(find.text('1 downloading'));
      expectTextFits(find.text('1 needs attention'));
      await expectAccessibleThroughout(tester, bothThemes: false);
      semantics.dispose();
      await app.stop(tester);
    });
  }
}

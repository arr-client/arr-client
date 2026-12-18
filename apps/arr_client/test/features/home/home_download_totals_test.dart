library;

import 'dart:async';

import 'package:arr_client/features/activity/queue/client_progress_controller.dart';
import 'package:arr_client/features/activity/queue/download_totals.dart';
import 'package:arr_client/features/activity/queue/queue_controller.dart';
import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../app/support.dart';
import '../../text_fits.dart';
import '../activity/queue/support.dart';

const _interval = Duration(seconds: 4);

const _mebi = 1024 * 1024;

const _longName = 'A Film With A Very Long Title That Has To Wrap Around Twice';

class _Setup {
  _Setup(this.app, this.queues, this.clients);

  final TestApp app;
  final QueueModule queues;
  final ProgressModule clients;

  FakeQueue get films => queues.of('Films');
}

Future<_Setup> _start(
  WidgetTester tester, {
  List<String> clientNames = const ['Seedbox'],
  Size size = const Size(400, 4000),
  double textScale = 1,
  bool trueBlack = false,
  bool dark = false,
}) async {
  useScreen(tester, size);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  if (dark) {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  }
  final queues = QueueModule();
  final clients = ProgressModule();
  final app = await TestApp.start(tester, modules: [queues, clients]);
  await app.add(queues, 'Films');
  for (final name in clientNames) {
    await app.add(clients, name);
  }
  if (trueBlack) await app.services.preferences.setTrueBlack(true);
  return _Setup(app, queues, clients);
}

Future<void> _show(WidgetTester tester, _Setup setup) async {
  await setup.app.pump(tester);
  await tester.tap(find.text('Overview'));
  await step(tester);
  await step(tester);
}

Future<void> _again(WidgetTester tester) async {
  await tester.pump(_interval);
  await step(tester);
}

Finder _fromClient() => find.byWidgetPredicate(
  (widget) =>
      widget is Text &&
      RegExp(r'^qBittorrent.*: \d+%').hasMatch(widget.data ?? ''),
);

void main() {
  testWidgets('Home shows the speed and time left of the client, and one '
      'line with the totals', (tester) async {
    final setup = await _start(tester, clientNames: ['Seedbox', 'Backup']);
    setup.films.items = [
      entry(1, 'Matched on the first client', downloadId: 'ABC'),
      entry(2, 'Matched on the second client', downloadId: 'DEF'),
      entry(3, 'Matched by no client', downloadId: 'ZZZ'),
    ];
    setup.clients.of('Seedbox').torrents = [
      torrent(
        'abc',
        progress: 0.637,
        speed: 4 * _mebi,
        eta: const Duration(minutes: 9),
      ),
    ];
    setup.clients.of('Backup').torrents = [
      torrent(
        'def',
        progress: 0.2,
        speed: 2 * _mebi,
        eta: const Duration(minutes: 3),
      ),
    ];

    await _show(tester, setup);

    expect(find.text('3 downloading'), findsOneWidget);
    expect(
      find.text('6.0 MiB/s in all · first done in about 3 min'),
      findsOneWidget,
    );
    expect(
      find.text('qBittorrent (Seedbox): 63% · Downloading'),
      findsOneWidget,
    );
    expect(find.text('4.0 MiB/s · 9 min remaining'), findsOneWidget);
    expect(
      find.text('qBittorrent (Backup): 20% · Downloading'),
      findsOneWidget,
    );
    expect(find.text('2.0 MiB/s · 3 min remaining'), findsOneWidget);
    expect(_fromClient(), findsNWidgets(2));
    expect(find.text('50% · 1.5 GiB left · 5 min remaining'), findsWidgets);
    await setup.app.stop(tester);
  });

  testWidgets('a client that cannot be read leaves the figures of the '
      'server, says so, and adds no speed', (tester) async {
    final setup = await _start(tester);
    setup.films.items = [entry(1, 'A film', downloadId: 'ABC')];
    setup.clients.of('Seedbox')
      ..torrents = [torrent('abc', speed: 4 * _mebi)]
      ..failure = const Unreachable();

    await _show(tester, setup);

    expect(find.text('1 downloading'), findsOneWidget);
    expect(find.textContaining('in all'), findsNothing);
    expect(find.textContaining('MiB/s'), findsNothing);
    expect(find.text('50% · 1.5 GiB left · 5 min remaining'), findsOneWidget);
    expect(
      find.text('Live progress from qBittorrent is unavailable.'),
      findsOneWidget,
    );
    await setup.app.stop(tester);
  });

  testWidgets('with no client configured there are no speed words at all', (
    tester,
  ) async {
    final setup = await _start(tester, clientNames: const []);
    setup.films.items = [
      entry(1, 'A film', downloadId: 'ABC'),
      entry(2, 'Another film', downloadId: 'DEF'),
    ];

    await _show(tester, setup);

    expect(find.text('2 downloading'), findsOneWidget);
    expect(find.textContaining('B/s'), findsNothing);
    expect(find.textContaining('in all'), findsNothing);
    expect(find.textContaining('first done'), findsNothing);
    expect(_fromClient(), findsNothing);
    expect(find.textContaining('unavailable'), findsNothing);
    await setup.app.stop(tester);
  });

  testWidgets('stuck and failed entries are counted apart, in words and '
      'colour', (tester) async {
    final setup = await _start(tester);
    setup.films.items = [
      entry(1, 'Moving', downloadId: 'ABC'),
      entry(2, 'Failed', trackedState: TrackedState.failed),
      entry(
        3,
        'Warned',
        status: QueueStatus.warning,
        severity: QueueSeverity.warning,
        messages: ['Stalled'],
      ),
    ];
    setup.clients.of('Seedbox').torrents = [
      torrent('abc', speed: _mebi, eta: const Duration(seconds: 20)),
    ];

    await _show(tester, setup);

    expect(find.text('1 downloading'), findsOneWidget);
    expect(find.text('2 need attention'), findsOneWidget);
    expect(
      find.text('1.0 MiB/s in all · first done in under 1 min'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.downloading), findsWidgets);
    expect(find.byIcon(Icons.error_outline), findsWidgets);
    await setup.app.stop(tester);
  });

  testWidgets('the count is a live region and the speed is not', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final setup = await _start(tester);
    setup.films.items = [entry(1, 'A film', downloadId: 'ABC')];
    setup.clients.of('Seedbox').torrents = [torrent('abc', speed: _mebi)];

    await _show(tester, setup);

    SemanticsData of(String text) =>
        tester.getSemantics(find.text(text)).getSemanticsData();
    expect(of('1 downloading').flagsCollection.isLiveRegion, isTrue);
    expect(of('1.0 MiB/s in all').flagsCollection.isLiveRegion, isFalse);

    setup.clients.of('Seedbox').torrents = [torrent('abc', speed: 3 * _mebi)];
    await _again(tester);
    expect(find.text('3.0 MiB/s in all'), findsOneWidget);
    expect(of('3.0 MiB/s in all').flagsCollection.isLiveRegion, isFalse);
    semantics.dispose();
    await setup.app.stop(tester);
  });

  testWidgets('a season pack is added up once', (tester) async {
    final setup = await _start(tester);
    setup.films.items = [
      entry(1, 'Episode one', downloadId: 'PACK'),
      entry(2, 'Episode two', downloadId: 'PACK'),
    ];
    setup.clients.of('Seedbox').torrents = [
      torrent('pack', speed: 4 * _mebi, eta: const Duration(minutes: 2)),
    ];

    await _show(tester, setup);

    expect(find.text('2 downloading'), findsOneWidget);
    expect(find.textContaining('4.0 MiB/s in all'), findsOneWidget);
    await setup.app.stop(tester);
  });

  testWidgets('the client is read only while Home is shown and something is '
      'downloading', (tester) async {
    final setup = await _start(tester);
    setup.films.items = [entry(1, 'A film', downloadId: 'ABC')];
    final client = setup.clients.of('Seedbox');
    client.torrents = [torrent('abc', speed: _mebi)];

    await _show(tester, setup);

    expect(client.reads, greaterThan(0));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    expect(container.read(clientProgressProvider).clients, hasLength(1));

    var before = client.reads;
    await _again(tester);
    expect(client.reads, greaterThan(before), reason: 'Home is shown');

    unawaited(setup.app.services.navigator.router!.push<void>('/search'));
    await step(tester);
    before = client.reads;
    await tester.pump(_interval * 3);
    expect(client.reads, before, reason: 'Home is covered');

    setup.app.services.navigator.router!.pop();
    await step(tester);
    expect(client.reads, greaterThan(before), reason: 'Home is back');

    setup.films.items = [];
    await _again(tester);
    await _again(tester);
    before = client.reads;
    await tester.pump(_interval * 3);
    expect(client.reads, before, reason: 'nothing is downloading');

    setup.films.items = [entry(1, 'A film', downloadId: 'ABC')];
    await _again(tester);
    await _again(tester);
    expect(client.reads, greaterThan(before), reason: 'a download began');
    await setup.app.stop(tester);
  });

  testWidgets('a moving torrent with no speed leaves the speed out, not '
      '0 B/s in all', (tester) async {
    final setup = await _start(tester);
    setup.films.items = [entry(1, 'A film', downloadId: 'ABC')];
    setup.clients.of('Seedbox').torrents = [
      torrent('abc', speed: 0, eta: const Duration(minutes: 3)),
    ];

    await _show(tester, setup);

    expect(find.text('1 downloading'), findsOneWidget);
    expect(find.textContaining('B/s in all'), findsNothing);
    expect(find.text('first done in about 3 min'), findsOneWidget);
    await setup.app.stop(tester);
  });

  group('the totals', () {
    ProviderContainer container(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

    testWidgets('leave out what no client knows', (tester) async {
      final setup = await _start(tester);
      setup.films.items = [
        entry(1, 'A film', downloadId: 'ABC'),
        entry(2, 'Another', downloadId: 'DEF'),
      ];
      setup.clients.of('Seedbox').torrents = [torrent('abc', speed: 0)];

      await _show(tester, setup);

      final queues = container(tester).read(queueProvider).queues;
      final totals = DownloadTotals.of([
        for (final queue in queues)
          for (final item in queue.items ?? const <QueueItem>[]) (queue, item),
      ], container(tester).read(clientProgressProvider));
      expect(totals.downloading, 2);
      expect(totals.speed, isNull);
      expect(totals.firstDone, isNull);
      final none = DownloadTotals.of([
        for (final queue in queues)
          for (final item in queue.items ?? const <QueueItem>[]) (queue, item),
      ], const ClientProgressState([]));
      expect(none.speed, isNull);
      expect(none.firstDone, isNull);
      await setup.app.stop(tester);
    });
  });

  for (final theme in ['light', 'dark', 'true black']) {
    for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
      testWidgets('fits 320 dp at ${(scale * 100).round()}% text in $theme', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final setup = await _start(
          tester,
          size: const Size(320, 6000),
          textScale: scale,
          dark: theme != 'light',
          trueBlack: theme == 'true black',
        );
        setup.films.items = [
          entry(1, _longName, downloadId: 'ABC'),
          entry(2, 'Failed', trackedState: TrackedState.failed),
        ];
        setup.clients.of('Seedbox').torrents = [
          torrent('abc', speed: 4 * _mebi, eta: const Duration(minutes: 3)),
        ];

        await _show(tester, setup);

        expect(tester.takeException(), isNull);
        expectTextFits(find.textContaining('1 downloading'));
        expectTextFits(find.textContaining('4.0 MiB/s in all'));
        expectTextFits(find.textContaining('1 needs attention'));
        if (scale == 1.0 || scale == 2.0 || scale == 3.0) {
          await expectAccessibleThroughout(tester, bothThemes: false);
        }
        semantics.dispose();
        await setup.app.stop(tester);
      });
    }
  }
}

library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../features/activity/queue/support.dart';
import '../support.dart';

const interval = Duration(seconds: 4);

const title = 'In the queue';

class DetailModule extends QueueModule {
  @override
  List<ModuleScreen> routes() => [
    ModuleScreen(
      path: 'films/detail/:kind/:itemId',
      builder: (context, instance, parameters) => Scaffold(
        appBar: AppBar(),
        body: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            DetailSlot(
              DetailSlotName.downloadProgress,
              item: ItemRef(
                instanceId: instance.instance.id,
                kind: MediaKind.values.byName(parameters['kind']!),
                remoteId: int.parse(parameters['itemId']!),
              ),
            ),
          ],
        ),
      ),
    ),
  ];
}

void main() {
  late DetailModule module;
  late ProgressModule clients;
  late TestApp app;
  late FakeQueue films;
  late FakeProgress client;

  Future<void> start(
    WidgetTester tester, {
    bool withClient = true,
    Size size = const Size(400, 800),
  }) async {
    useScreen(tester, size);
    module = DetailModule();
    clients = ProgressModule();
    films = module.of('Films');
    client = clients.of('Seedbox');
    app = await TestApp.start(tester, modules: [module, clients]);
    await app.add(module, 'Films');
    await app.add(module, 'Others');
    if (withClient) await app.add(clients, 'Seedbox');
    await app.pump(tester);
    await go(tester, 'More');
    films.reads = 0;
    module.of('Others').reads = 0;
  }

  String idOf(String name) => app.services.registry.scope!.instances
      .firstWhere((active) => active.instance.name == name)
      .instance
      .id;

  ItemRef refTo(MediaKind kind, int id) =>
      ItemRef(instanceId: idOf('Films'), kind: kind, remoteId: id);

  Future<void> open(WidgetTester tester, MediaKind kind, int id) async {
    unawaited(
      app.services.navigator.router!.push<void>(
        '/instances/${idOf('Films')}/films/detail/${kind.name}/$id',
      ),
    );
    await step(tester);
  }

  Future<void> badgeReads(WidgetTester tester) async {
    await tester.pump(interval);
    await step(tester);
  }

  QueueItem movie(int id, int movieId, {String? downloadId = 'own'}) => entry(
    id,
    'Release $id',
    downloadId: downloadId,
    itemRef: refTo(MediaKind.movie, movieId),
  );

  testWidgets("shows the movie's download with the client's figures", (
    tester,
  ) async {
    await start(tester);
    films.items = [
      movie(1, 7, downloadId: 'ABC'),
      movie(2, 8, downloadId: 'def'),
    ];
    client.torrents = [
      torrent(
        'abc',
        progress: 0.637,
        speed: 4 * 1024 * 1024,
        eta: const Duration(minutes: 3),
      ),
      torrent('def'),
    ];

    await badgeReads(tester);
    await open(tester, MediaKind.movie, 7);

    expect(find.text(title), findsOneWidget);
    expect(find.text('Release 1'), findsOneWidget);
    expect(find.text('Release 2'), findsNothing);
    expect(find.text('50% · 1.5 GiB left · 5 min remaining'), findsOneWidget);
    expect(find.text('qBittorrent: 63% · Downloading'), findsOneWidget);
    expect(find.text('4.0 MiB/s · 3 min remaining'), findsOneWidget);
    expect(find.text('For the whole download'), findsNothing);

    client.torrents = [torrent('abc', progress: 0.9)];
    await tester.pump(interval);
    await step(tester);
    expect(find.text('qBittorrent: 90% · Downloading'), findsOneWidget);

    await tester.tap(find.text('Open in queue'));
    await step(tester);
    expect(find.text('Queue entry'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('a stuck download says why, in words and with an icon', (
    tester,
  ) async {
    await start(tester);
    films.items = [
      entry(
        1,
        'Blocked release',
        status: QueueStatus.completed,
        trackedState: TrackedState.importBlocked,
        severity: QueueSeverity.warning,
        messages: ['No files found are eligible for import'],
        itemRef: refTo(MediaKind.movie, 7),
      ),
      entry(
        2,
        'Broken release',
        status: QueueStatus.failed,
        trackedState: TrackedState.failed,
        severity: QueueSeverity.error,
        messages: ['The download failed'],
        itemRef: refTo(MediaKind.movie, 7),
      ),
    ];

    await badgeReads(tester);
    await open(tester, MediaKind.movie, 7);

    expect(find.text('Blocked release'), findsOneWidget);
    expect(find.text('Broken release'), findsOneWidget);
    expect(find.textContaining('Warning'), findsWidgets);
    expect(find.textContaining('Error'), findsWidgets);
    expect(find.text('No files found are eligible for import'), findsOne);
    expect(find.text('The download failed'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_outlined), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text('Open in queue'), findsNWidgets(2));
    await app.stop(tester);
  });

  testWidgets('says that the queue could not be read, never that nothing is '
      'downloading', (tester) async {
    await start(tester);
    films.failure = const Unreachable();
    await open(tester, MediaKind.movie, 7);
    await tester.pump(interval);
    await step(tester);

    expect(find.text(title), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Retry'), findsOneWidget);
    expect(find.text('Open in queue'), findsNothing);

    films
      ..failure = null
      ..items = [movie(1, 7)];
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await step(tester);
    expect(find.widgetWithText(TextButton, 'Retry'), findsNothing);
    expect(find.text('Release 1'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('a season pack is shown once for its series, and says that the '
      'figures are for all of it', (tester) async {
    await start(tester);
    films.items = [
      for (var id = 1; id <= 3; id++)
        entry(
          id,
          'Season pack',
          downloadId: 'pack',
          itemRef: refTo(MediaKind.episode, id),
          parent: refTo(MediaKind.series, 5),
        ),
    ];
    client.torrents = [torrent('pack')];

    await badgeReads(tester);
    await open(tester, MediaKind.series, 5);

    expect(find.text('Season pack'), findsOneWidget);
    expect(find.text('3 queue entries'), findsOneWidget);
    expect(find.text('qBittorrent: 50% · Downloading'), findsOneWidget);
    expect(find.text('For the whole download'), findsOneWidget);

    app.services.navigator.router!.pop();
    await step(tester);
    await open(tester, MediaKind.episode, 2);

    expect(find.text('Season pack'), findsOneWidget);
    expect(find.textContaining('queue entries'), findsNothing);
    expect(find.text('For the whole download'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets("a Usenet download has the server's progress only, and no "
      'client is read for it', (tester) async {
    await start(tester);
    films.items = [
      QueueItem(
        id: 1,
        title: 'From Usenet',
        status: QueueStatus.downloading,
        trackedState: TrackedState.downloading,
        severity: QueueSeverity.ok,
        progress: 0.25,
        sizeLeft: 0,
        protocol: DownloadProtocol.usenet,
        downloadId: 'nzb',
        itemRef: refTo(MediaKind.movie, 7),
      ),
    ];
    client.failure = const Unreachable();

    await open(tester, MediaKind.movie, 7);
    await tester.pump(interval * 2);

    expect(find.text('25%'), findsOneWidget);
    expect(find.textContaining('qBittorrent'), findsNothing);
    expect(client.reads, 0);
    await app.stop(tester);
  });

  testWidgets('says that live progress is unavailable, and recovers', (
    tester,
  ) async {
    const notice = 'Live progress from qBittorrent is unavailable.';
    await start(tester);
    films.items = [movie(1, 7, downloadId: 'abc')];
    client
      ..torrents = [torrent('abc')]
      ..failure = const Unreachable();

    await badgeReads(tester);
    await open(tester, MediaKind.movie, 7);

    expect(find.text(notice), findsOneWidget);
    expect(find.text('50% · 1.5 GiB left · 5 min remaining'), findsOneWidget);

    client.failure = null;
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await step(tester);
    expect(find.text(notice), findsNothing);
    expect(find.text('qBittorrent: 50% · Downloading'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('says that the queue shown is old when it cannot be read', (
    tester,
  ) async {
    await start(tester);
    films.items = [movie(1, 7)];
    await badgeReads(tester);
    await open(tester, MediaKind.movie, 7);

    films.failure = const Unreachable();
    await tester.pump(interval);
    await step(tester);

    expect(find.text('Release 1'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Retry'), findsOneWidget);

    films.failure = null;
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await step(tester);
    expect(find.widgetWithText(TextButton, 'Retry'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('is empty for an item with nothing queued, and reads no client', (
    tester,
  ) async {
    await start(tester);
    films.items = [movie(1, 8)];

    await badgeReads(tester);
    await open(tester, MediaKind.movie, 7);
    await tester.pump(interval);

    expect(find.text(title), findsNothing);
    expect(client.reads, 0);
    await app.stop(tester);
  });

  testWidgets('without a download client it still shows the queue entry', (
    tester,
  ) async {
    await start(tester, withClient: false);
    films.items = [movie(1, 7)];

    await open(tester, MediaKind.movie, 7);
    await tester.pump(interval * 2);

    expect(find.text(title), findsOneWidget);
    expect(find.text('Release 1'), findsOneWidget);
    expect(find.text('50% · 1.5 GiB left · 5 min remaining'), findsOneWidget);
    expect(client.reads, 0);
    await app.stop(tester);
  });

  testWidgets('reads the client only while it is on screen, the queue for the '
      'badge while the app is in front', (tester) async {
    await start(tester);
    films.items = [movie(1, 7, downloadId: 'abc')];
    client.torrents = [torrent('abc')];
    await tester.pump(interval * 2);
    expect(client.reads, 0);
    expect(films.reads, greaterThan(0));
    expect(module.of('Others').reads, greaterThan(0));

    await open(tester, MediaKind.movie, 7);
    await tester.pump(interval);
    await step(tester);
    expect(client.reads, greaterThan(0));

    unawaited(app.services.navigator.router!.push<void>('/profiles'));
    await step(tester);
    final clientReads = client.reads;
    await tester.pump(interval * 3);
    expect(client.reads, clientReads);

    app.services.navigator.router!.pop();
    await step(tester);
    app.services.navigator.router!.pop();
    await step(tester);
    final filmReads = films.reads;

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await step(tester);
    await tester.pump(interval * 3);
    expect(films.reads, filmReads);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await step(tester);
    expect(films.reads, greaterThan(filmReads));

    final afterClient = client.reads;
    await tester.pump(interval * 3);
    expect(client.reads, afterClient);
    await app.stop(tester);
  });

  for (final (brightness, scale) in [
    for (final brightness in Brightness.values)
      for (final scale in [1.0, 2.0, 3.0]) (brightness, scale),
  ]) {
    testWidgets('fits large text at $scale in $brightness', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final semantics = tester.ensureSemantics();
      await start(tester, size: const Size(320, 640));
      films.items = [
        movie(1, 7, downloadId: 'abc'),
        movie(2, 7, downloadId: 'abc'),
        entry(
          3,
          'Stuck release',
          status: QueueStatus.failed,
          trackedState: TrackedState.failed,
          severity: QueueSeverity.error,
          messages: ['The download failed with a long reason'],
          itemRef: refTo(MediaKind.movie, 7),
        ),
      ];
      client.torrents = [torrent('abc', eta: const Duration(days: 3))];

      await badgeReads(tester);
      await open(tester, MediaKind.movie, 7);

      expect(find.text(title), findsOneWidget);
      await expectAccessibleThroughout(tester);
      semantics.dispose();
      await app.stop(tester);
    });
  }
}

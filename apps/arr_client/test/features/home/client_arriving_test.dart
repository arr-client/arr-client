library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/home/coming_data.dart';
import 'package:arr_client/features/home/coming_rail.dart';
import 'package:arr_client/features/home/dashboard/client_dashboard.dart';
import 'package:arr_client/features/home/service_page.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart';
import '../../text_fits.dart';
import '../activity/queue/support.dart' show FakeQueue, QueueModule;
import 'support.dart' show ArtworkSpy;

final _noon = DateTime(2026, 11, 26, 12);

const _heading = 'Coming to your library';

const _busy = ClientSummary(
  downloading: 2,
  completed: 5,
  stalled: 1,
  paused: 3,
  errored: 1,
  total: 12,
  downSpeed: 1572864,
  upSpeed: 262144,
  downLimit: 2097152,
  upLimit: 524288,
  connection: ClientConnection.connected,
  freeSpace: 549755813888,
  allTimeDownloaded: 10737418240,
  allTimeUploaded: 21474836480,
  ratio: 2,
);

ClientSummary _summary({
  ClientConnection connection = ClientConnection.connected,
  int? freeSpace = 549755813888,
  int downloading = 2,
  int total = 12,
  int? downLimit = 2097152,
  int? upLimit = 524288,
  double? ratio = 2,
  int? allTime = 10737418240,
}) => ClientSummary(
  downloading: downloading,
  completed: 5,
  stalled: 0,
  paused: 0,
  errored: 0,
  total: total,
  downSpeed: 1572864,
  upSpeed: 262144,
  downLimit: downLimit,
  upLimit: upLimit,
  connection: connection,
  freeSpace: freeSpace,
  allTimeDownloaded: allTime,
  allTimeUploaded: allTime,
  ratio: ratio,
);

class _Client implements TorrentClientOverview {
  var summaryValue = _busy;
  ServiceFailure? failure;
  Completer<void>? hold;
  var reads = 0;

  @override
  ServiceResult<ClientSummary> summary() async {
    reads++;
    await hold?.future;
    final failed = failure;
    return failed == null ? Ok(summaryValue) : Err(failed);
  }

  @override
  ServiceResult<List<DownloadProgress>> progress() async => const Ok([]);

  @override
  ModuleRoute get torrentsRoute =>
      const ModuleRoute(instanceId: 'i', path: 'qbittorrent/torrents');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Health implements HealthProvider {
  @override
  bool get providesDiskSpace => false;

  @override
  ServiceResult<List<HealthIssue>> health() async => const Ok([]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ClientModule extends FakeModule {
  _ClientModule()
    : super(
        'qbittorrent',
        offers: const {CapabilityKind.downloadProgress, CapabilityKind.health},
        category: ModuleCategory.downloadClient,
      );

  final clients = <String, _Client>{};

  _Client of(String name) => clients.putIfAbsent(name, _Client.new);

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (DownloadProgressProvider) => of(context.instance.name),
      const (HealthProvider) => _Health(),
      _ => null,
    };
    return found as T?;
  }
}

class _Usenet implements DownloadProgressProvider {
  @override
  ServiceResult<List<DownloadProgress>> progress() async => const Ok([]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UsenetModule extends FakeModule {
  _UsenetModule()
    : super(
        'sabnzbd',
        offers: const {CapabilityKind.downloadProgress},
        category: ModuleCategory.downloadClient,
      );

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (DownloadProgressProvider) => _Usenet(),
      _ => null,
    };
    return found as T?;
  }
}

class _Counting extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

List<MediaImage> _poster(String name) => [
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

QueueItem _film(
  _Page page,
  int id,
  String title, {
  Duration? eta = const Duration(minutes: 20),
  double progress = 0.5,
  String? client = 'Seedbox',
  DownloadProtocol protocol = DownloadProtocol.torrent,
  bool withRef = true,
}) => QueueItem(
  id: id,
  title: '$title.2020.1080p.WEB',
  status: QueueStatus.downloading,
  trackedState: TrackedState.downloading,
  severity: QueueSeverity.ok,
  progress: progress,
  sizeLeft: 1536 * 1024 * 1024,
  protocol: protocol,
  downloadId: 'download-$id',
  eta: eta,
  quality: const Quality(id: 3, name: 'WEBDL-1080p'),
  downloadClient: client,
  itemRef: withRef
      ? ItemRef(instanceId: page.filmsId, kind: MediaKind.movie, remoteId: id)
      : null,
  movie: QueueMovie(title: title, images: _poster('m$id')),
);

class _Page {
  _Page._(
    this.app,
    this.module,
    this.queues,
    this.id,
    this.otherId,
    this.films,
  );

  final TestApp app;
  final _ClientModule module;
  final QueueModule queues;
  final String id;
  final String otherId;
  final String films;

  String get filmsId => films;

  _Client get client => module.of('Seedbox');

  FakeQueue get queue => queues.of('Films');

  static Future<_Page> start(
    WidgetTester tester, {
    Size size = const Size(400, 3000),
    bool artwork = true,
    bool usenet = false,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final module = _ClientModule();
    final queues = QueueModule(library: FakeLibrary(items: <LibraryItem>[]));
    final box = _UsenetModule();
    final app = await TestApp.start(
      tester,
      modules: [module, queues, if (usenet) box],
    );
    final id = await app.add(module, 'Seedbox');
    final other = await app.add(module, 'Other box');
    final films = await app.add(queues, 'Films');
    if (usenet) await app.add(box, 'Usenet box');
    if (!artwork) {
      await app.services.preferences.setLoadThirdPartyArtwork(false);
    }
    return _Page._(app, module, queues, id, other, films);
  }

  Future<void> pump(
    WidgetTester tester, {
    double? textScale,
    bool trueBlack = false,
    bool rtl = false,
    ThemeMode mode = ThemeMode.system,
    List<Override> overrides = const [],
    String? pageId,
    Widget Function(String id)? home,
  }) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) =>
              home?.call(pageId ?? id) ?? ServicePage(instanceId: pageId ?? id),
        ),
        GoRoute(
          path: '/:rest(.*)',
          builder: (context, state) => ServicePage(instanceId: id),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appServicesProvider.overrideWithValue(app.services),
          clockProvider.overrideWithValue(() => _noon),
          ...overrides,
        ],
        retry: (_, _) => null,
        child: MaterialApp.router(
          routerConfig: router,
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: trueBlack),
          themeMode: mode,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: MediaQuery(
              data: textScale == null
                  ? MediaQuery.of(context)
                  : MediaQuery.of(context)
                        .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> stop(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 11));
    await app.stop(tester);
  }
}

Finder _details() => find.byKey(const ValueKey('client-details'));

Finder _railCards() => find.descendant(
  of: find.byType(ComingRail),
  matching: find.byType(PosterCard, skipOffstage: false),
);

Finder _card(String title) => find.descendant(
  of: find.byType(ComingRail),
  matching: find.byWidgetPredicate(
    (widget) => widget is PosterCard && widget.title == title,
    skipOffstage: false,
  ),
);

Finder _scrollable() => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

double _top(WidgetTester tester, Finder finder) =>
    tester.getTopLeft(finder.first).dy;

Future<void> _open(WidgetTester tester) async {
  await tester.ensureVisible(_details());
  await tester.pump();
  await tester.tap(_details());
  await tester.pumpAndSettle();
}

Future<void> _tick(WidgetTester tester, [int seconds = 4]) async {
  await tester.pump(Duration(seconds: seconds));
  await tester.pump(const Duration(milliseconds: 100));
}

const _rows = [
  'client-connection',
  'client-space',
  'client-down-limit',
  'client-up-limit',
  'client-all-time',
  'client-ratio',
];

Finder _row(String key) => find.byKey(ValueKey(key));

void main() {
  group('logic', () {
    QueueItem item({
      String? client,
      DownloadProtocol protocol = DownloadProtocol.torrent,
    }) => QueueItem(
      id: 1,
      title: 'T',
      status: QueueStatus.downloading,
      trackedState: TrackedState.downloading,
      severity: QueueSeverity.ok,
      progress: 0.5,
      sizeLeft: 1,
      protocol: protocol,
      downloadClient: client,
    );

    test('a torrent that names this client or no client arrives here', () {
      expect(arrivesAtClient(item(), 'seedbox', {'other box'}), isTrue);
      expect(
        arrivesAtClient(item(client: 'Seedbox'), 'seedbox', {'other box'}),
        isTrue,
      );
      expect(
        arrivesAtClient(item(client: 'qBittorrent'), 'seedbox', {'other box'}),
        isTrue,
      );
    });

    test('a torrent that names another torrent client is left to it', () {
      expect(
        arrivesAtClient(item(client: 'Other Box'), 'seedbox', {'other box'}),
        isFalse,
      );
    });

    test('a torrent that names this client wins over a same name', () {
      expect(
        arrivesAtClient(item(client: 'Seedbox'), 'seedbox', {'seedbox'}),
        isTrue,
      );
    });

    test('a usenet download never arrives at a torrent client', () {
      expect(
        arrivesAtClient(
          item(protocol: DownloadProtocol.usenet),
          'seedbox',
          const {},
        ),
        isFalse,
      );
      expect(
        arrivesAtClient(
          item(protocol: DownloadProtocol.unknown),
          'seedbox',
          const {},
        ),
        isTrue,
      );
    });
  });

  group('the rail', () {
    testWidgets('two matched torrents are two posters with a ready time, '
        'above the counts', (tester) async {
      final semantics = tester.ensureSemantics();
      final page = await _Page.start(tester);
      page.queue.items = [
        _film(page, 1, 'Later Film', eta: const Duration(hours: 1)),
        _film(page, 2, 'Sooner Film', eta: const Duration(minutes: 20)),
      ];
      await page.pump(tester);

      expect(find.byType(ComingRail), findsOneWidget);
      expect(
        tester.widget<ComingRail>(find.byType(ComingRail)).clientId,
        page.id,
      );
      expect(find.text(_heading), findsOneWidget);
      expect(_railCards(), findsNWidgets(2));
      expect(
        tester.widget<PosterCard>(_card('Sooner Film')).reason,
        'Ready in 20 min',
      );
      expect(
        tester.widgetList<PosterCard>(_railCards()).map((card) => card.title),
        ['Sooner Film', 'Later Film'],
      );
      expect(find.text('2 downloading'), findsNothing);
      expect(
        _top(tester, find.text(_heading)),
        lessThan(_top(tester, find.text('Torrents'))),
      );
      expect(
        _top(tester, find.text(_heading)),
        lessThan(_top(tester, find.text('Downloading at 1.5 MiB/s'))),
      );
      semantics.dispose();
      await page.stop(tester);
    });

    testWidgets('no matched torrent hides the rail and says how many '
        'are downloading', (tester) async {
      final page = await _Page.start(tester);
      await page.pump(tester);

      expect(find.text(_heading), findsNothing);
      expect(_railCards(), findsNothing);
      expect(find.text('2 downloading'), findsOneWidget);
      expect(
        _top(tester, find.text('2 downloading')),
        lessThan(_top(tester, find.text('Torrents'))),
      );
      await page.stop(tester);
    });

    testWidgets('a torrent with no library match stays a line, not a '
        'poster', (tester) async {
      final page = await _Page.start(tester);
      page.queue.items = [_film(page, 1, 'Nameless', withRef: false)];
      await page.pump(tester);

      expect(find.text(_heading), findsNothing);
      expect(find.text('2 downloading'), findsOneWidget);
      await page.stop(tester);
    });

    testWidgets('nothing downloading says no line and no rail', (tester) async {
      final page = await _Page.start(tester);
      page.client.summaryValue = _summary(downloading: 0);
      await page.pump(tester);

      expect(find.text(_heading), findsNothing);
      expect(find.textContaining(' downloading'), findsNothing);
      await page.stop(tester);
    });

    testWidgets('the line goes when the rail comes and returns when it '
        'goes', (tester) async {
      final page = await _Page.start(tester);
      await page.pump(tester);
      expect(find.text('2 downloading'), findsOneWidget);

      page.queue.items = [_film(page, 1, 'Arriving Film')];
      await _tick(tester);
      expect(find.text(_heading), findsOneWidget);
      expect(find.text('2 downloading'), findsNothing);

      page.queue.items = [];
      await _tick(tester);
      expect(find.text(_heading), findsNothing);
      expect(find.text('2 downloading'), findsOneWidget);
      await page.stop(tester);
    });

    testWidgets('shows what is arriving at this client and not at another '
        'torrent client or on usenet', (tester) async {
      final page = await _Page.start(tester);
      page.queue.items = [
        _film(page, 1, 'Here Film'),
        _film(page, 2, 'Unnamed Film', client: null),
        _film(page, 3, 'Other Film', client: 'Other box'),
        _film(page, 4, 'Usenet Film', protocol: DownloadProtocol.usenet),
      ];
      await page.pump(tester);

      expect(
        tester.widgetList<PosterCard>(_railCards()).map((card) => card.title),
        ['Here Film', 'Unnamed Film'],
      );
      await page.stop(tester);
    });

    testWidgets('an entry that names a client that is not a torrent client '
        'stays', (tester) async {
      final page = await _Page.start(tester, usenet: true);
      page.queue.items = [
        _film(page, 1, 'Here Film'),
        _film(page, 2, 'Named Film', client: 'Usenet box'),
        _film(page, 3, 'Other Film', client: 'Other box'),
      ];
      await page.pump(tester);

      expect(
        tester.widgetList<PosterCard>(_railCards()).map((card) => card.title),
        ['Here Film', 'Named Film'],
      );
      await page.stop(tester);
    });

    testWidgets('keeps the queue polled and the rail current when nothing '
        'else on the page watches it', (tester) async {
      final page = await _Page.start(tester);
      page.queue.items = [_film(page, 1, 'First Film')];
      await page.pump(
        tester,
        home: (id) => Scaffold(
          body: CustomScrollView(slivers: [ClientArriving(instanceId: id)]),
        ),
      );
      final before = page.queue.reads;
      expect(before, greaterThan(0));
      expect(_railCards(), findsOneWidget);

      page.queue.items = [
        _film(page, 1, 'First Film'),
        _film(page, 2, 'Second Film'),
      ];
      await _tick(tester);
      await _tick(tester);
      expect(page.queue.reads, greaterThan(before));
      expect(_railCards(), findsNWidgets(2));
      await page.stop(tester);
    });

    testWidgets('the other client page shows its own torrents', (tester) async {
      final page = await _Page.start(tester);
      page.queue.items = [
        _film(page, 1, 'Here Film'),
        _film(page, 3, 'Other Film', client: 'Other box'),
      ];
      await page.pump(tester, pageId: page.otherId);

      expect(
        tester.widgetList<PosterCard>(_railCards()).map((card) => card.title),
        ['Other Film'],
      );
      await page.stop(tester);
    });

    testWidgets('is the rail of Home and adds no poll of its own', (
      tester,
    ) async {
      final page = await _Page.start(tester);
      page.queue.items = [_film(page, 1, 'Arriving Film')];
      await page.pump(tester);
      final queueBefore = page.queue.reads;
      final clientBefore = page.client.reads;
      expect(queueBefore, greaterThan(0));
      expect(clientBefore, 1);

      await _tick(tester);
      expect(page.queue.reads, queueBefore + 1);
      await _tick(tester);
      expect(page.queue.reads, queueBefore + 2);
      expect(page.client.reads, greaterThan(clientBefore));
      expect(page.client.reads, lessThanOrEqualTo(clientBefore + 2));
      expect(find.byType(ComingRail), findsOneWidget);
      await page.stop(tester);
    });

    testWidgets('a queue that fails shows no rail and the line stays', (
      tester,
    ) async {
      final page = await _Page.start(tester);
      page.queue
        ..items = [_film(page, 1, 'Arriving Film')]
        ..failure = const Unreachable();
      await page.pump(tester);

      expect(find.text(_heading), findsNothing);
      expect(find.text('2 downloading'), findsOneWidget);
      await page.stop(tester);
    });

    testWidgets('a queue that has not answered shows no rail yet', (
      tester,
    ) async {
      final page = await _Page.start(tester);
      final gate = Completer<void>();
      page.queue
        ..items = [_film(page, 1, 'Arriving Film')]
        ..readGate = gate;
      await page.pump(tester);

      expect(find.text(_heading), findsNothing);
      gate.complete();
      await _tick(tester);
      expect(find.text(_heading), findsOneWidget);
      await page.stop(tester);
    });

    testWidgets('a client summary that is loading or failed leaves the '
        'rail and hides the line and the Details', (tester) async {
      final page = await _Page.start(tester);
      page.queue.items = [_film(page, 1, 'Arriving Film')];
      page.client.failure = const Unreachable();
      await page.pump(tester);

      expect(find.text(_heading), findsOneWidget);
      expect(_details(), findsNothing);
      expect(find.text('2 downloading'), findsNothing);
      await page.stop(tester);
    });

    testWidgets('a stale summary keeps its Details with the last values', (
      tester,
    ) async {
      final page = await _Page.start(tester);
      await page.pump(tester);
      page.client.failure = const Unreachable();
      await _tick(tester, 5);
      await _tick(tester, 5);

      expect(_details(), findsOneWidget);
      await _open(tester);
      expect(find.text('Share ratio 2.00'), findsOneWidget);
      await page.stop(tester);
    });

    testWidgets('tapping a poster opens the title through the rail of Home', (
      tester,
    ) async {
      final page = await _Page.start(tester);
      page.queue.items = [_film(page, 1, 'Arriving Film')];
      await page.pump(tester);

      expect(
        tester.widget<PosterCard>(_card('Arriving Film')).onTap,
        isNotNull,
      );
      await page.stop(tester);
    });
  });

  group('details', () {
    testWidgets('are closed at first and keep the technical rows out of '
        'the page', (tester) async {
      final semantics = tester.ensureSemantics();
      final page = await _Page.start(tester);
      await page.pump(tester);

      expect(find.text('Details'), findsOneWidget);
      for (final key in _rows) {
        expect(_row(key), findsNothing, reason: key);
      }
      expect(find.text('Share ratio 2.00'), findsNothing);
      expect(find.text('Downloading at 1.5 MiB/s'), findsOneWidget);
      expect(find.text('Uploading at 256.0 KiB/s'), findsOneWidget);
      expect(
        tester.getSemantics(_details()),
        isSemantics(hasExpandedState: true, isExpanded: false),
      );
      semantics.dispose();
      await page.stop(tester);
    });

    testWidgets('open on a tap, close on the next, and say which to a '
        'screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      final page = await _Page.start(tester);
      await page.pump(tester);

      await _open(tester);
      for (final key in _rows) {
        expect(_row(key), findsOneWidget, reason: key);
      }
      expect(
        tester.getSemantics(_details()),
        isSemantics(hasExpandedState: true, isExpanded: true),
      );
      await _open(tester);
      for (final key in _rows) {
        expect(_row(key), findsNothing, reason: key);
      }
      expect(
        tester.getSemantics(_details()),
        isSemantics(hasExpandedState: true, isExpanded: false),
      );
      semantics.dispose();
      await page.stop(tester);
    });

    testWidgets('are heard as a heading that can be expanded', (tester) async {
      final semantics = tester.ensureSemantics();
      final page = await _Page.start(tester);
      await page.pump(tester);

      expect(
        tester.getSemantics(find.text('Details')),
        isSemantics(label: 'Details', isHeader: true),
      );
      expect(
        find.descendant(of: _details(), matching: find.byType(SectionHeading)),
        findsOneWidget,
      );
      semantics.dispose();
      await page.stop(tester);
    });

    testWidgets('open from the keyboard', (tester) async {
      final page = await _Page.start(tester);
      await page.pump(tester);

      bool onDetails() {
        var found = false;
        FocusManager.instance.primaryFocus?.context?.visitAncestorElements((
          element,
        ) {
          if (element.widget.key == const ValueKey('client-details')) {
            found = true;
            return false;
          }
          return true;
        });
        return found;
      }

      for (var i = 0; i < 80 && !onDetails(); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(onDetails(), isTrue);
      expect(_row('client-ratio'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_row('client-ratio'), findsOneWidget);
      await page.stop(tester);
    });

    testWidgets('the header is at least 48 dp high and wide to tap', (
      tester,
    ) async {
      final page = await _Page.start(tester);
      await page.pump(tester);

      expect(tester.getSize(_details()).height, greaterThanOrEqualTo(48));
      final inkWell = find.descendant(
        of: _details(),
        matching: find.byType(InkWell),
      );
      expect(inkWell, findsWidgets);
      final target = tester.getSize(inkWell.first);
      expect(target.height, greaterThanOrEqualTo(48));
      expect(target.width, greaterThanOrEqualTo(48));
      expect(tester.widget<ListTile>(_details()).minTileHeight, 48);
      await page.stop(tester);
    });

    testWidgets('stay open through a poll and show the new values', (
      tester,
    ) async {
      final page = await _Page.start(tester);
      await page.pump(tester);
      await _open(tester);
      expect(find.text('Share ratio 2.00'), findsOneWidget);

      page.client.summaryValue = _summary(ratio: 3);
      await _tick(tester, 5);
      await _tick(tester, 5);
      expect(find.text('Share ratio 3.00'), findsOneWidget);
      await page.stop(tester);
    });

    for (final (label, summary, expectedAway) in [
      ('connected', _summary(), <String>[]),
      (
        'firewalled',
        _summary(connection: ClientConnection.firewalled),
        ['client-connection'],
      ),
      (
        'disconnected',
        _summary(connection: ClientConnection.disconnected),
        ['client-connection'],
      ),
      ('low on space', _summary(freeSpace: 2147483648), ['client-space']),
    ]) {
      testWidgets('every technical row is reachable, $label, and no row '
          'is shown twice', (tester) async {
        final page = await _Page.start(tester);
        page.client.summaryValue = summary;
        await page.pump(tester);

        for (final key in _rows) {
          final away = expectedAway.contains(key);
          expect(_row(key), away ? findsOneWidget : findsNothing, reason: key);
        }
        await _open(tester);
        for (final key in _rows) {
          expect(_row(key), findsOneWidget, reason: key);
        }
        await page.stop(tester);
      });
    }

    testWidgets('a firewalled or disconnected client and low space stay '
        'in view with Details closed, in words and icons', (tester) async {
      final page = await _Page.start(tester);
      page.client.summaryValue = _summary(
        connection: ClientConnection.firewalled,
        freeSpace: 2147483648,
      );
      await page.pump(tester);

      expect(
        find.text('Firewalled: incoming connections may be blocked'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.shield_outlined), findsOneWidget);
      expect(find.text('Low disk space: 2.0 GiB free'), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_outlined), findsOneWidget);
      expect(find.text('Share ratio 2.00'), findsNothing);
      await page.stop(tester);
    });

    testWidgets('a connected client keeps the connection inside Details', (
      tester,
    ) async {
      final page = await _Page.start(tester);
      await page.pump(tester);

      expect(find.text('Connected to the network'), findsNothing);
      await _open(tester);
      expect(find.text('Connected to the network'), findsOneWidget);
      await page.stop(tester);
    });

    testWidgets('the errored, stalled and paused counts stay in the tiles', (
      tester,
    ) async {
      final page = await _Page.start(tester);
      await page.pump(tester);

      expect(find.text('With an error'), findsOneWidget);
      expect(find.text('Stalled'), findsOneWidget);
      expect(find.text('Paused or stopped'), findsOneWidget);
      await page.stop(tester);
    });

    testWidgets('a client with nothing to fold shows no Details', (
      tester,
    ) async {
      final page = await _Page.start(tester);
      page.client.summaryValue = _summary(
        connection: ClientConnection.unknown,
        freeSpace: null,
        downLimit: null,
        upLimit: null,
        ratio: null,
        allTime: null,
      );
      await page.pump(tester);

      expect(_details(), findsNothing);
      expect(find.text('Details'), findsNothing);
      await page.stop(tester);
    });

    testWidgets('an empty client still folds its rows', (tester) async {
      final page = await _Page.start(tester);
      page.client.summaryValue = _summary(total: 0, downloading: 0);
      await page.pump(tester);

      expect(find.text('qBittorrent has no torrents.'), findsOneWidget);
      expect(_details(), findsOneWidget);
      expect(_row('client-ratio'), findsNothing);
      await _open(tester);
      expect(_row('client-ratio'), findsOneWidget);
      await page.stop(tester);
    });
  });

  group('artwork', () {
    testWidgets('on asks for the posters and loads them', (tester) async {
      final spy = ArtworkSpy();
      final page = await _Page.start(tester);
      page.queue.items = [_film(page, 7, 'Arriving Film')];
      await page.pump(tester, overrides: [spy.override]);

      expect(spy.asked, contains(Uri.parse('https://images.invalid/m7.jpg')));
      await page.stop(tester);
    });

    testWidgets('off asks for nothing, makes no request and shows a '
        'typographic tile', (tester) async {
      final counter = _Counting();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final spy = ArtworkSpy();
      final page = await _Page.start(tester, artwork: false);
      page.queue.items = [
        _film(page, 7, 'Arriving Film'),
        _film(page, 8, 'Second Film'),
      ];
      await page.pump(tester, overrides: [spy.override]);

      expect(_railCards(), findsNWidgets(2));
      expect(spy.served, isEmpty);
      expect(counter.clients, 0);
      final images = find.descendant(
        of: find.byType(ComingRail),
        matching: find.byWidgetPredicate((widget) {
          if (widget is Image || widget is FadeInImage) return true;
          if (widget is DecoratedBox) {
            final decoration = widget.decoration;
            return decoration is BoxDecoration && decoration.image != null;
          }
          return false;
        }, skipOffstage: false),
      );
      for (final element in images.evaluate()) {
        final widget = element.widget;
        if (widget is Image) {
          var provider = widget.image;
          while (provider is ResizeImage) {
            provider = provider.imageProvider;
          }
          expect(provider, isA<AssetImage>());
        } else {
          fail('a picture other than a bundled asset: $widget');
        }
      }
      expect(
        find.descendant(
          of: find.byType(ComingRail),
          matching: find.text('Arriving Film'),
        ),
        findsWidgets,
      );
      await page.stop(tester);
    });
  });

  group('reading', () {
    testWidgets('a screen reader meets the rail, then the counts, then '
        'Details, each heading a header', (tester) async {
      final semantics = tester.ensureSemantics();
      final page = await _Page.start(tester);
      page.queue.items = [
        _film(page, 1, 'Later Film', eta: const Duration(hours: 1)),
        _film(page, 2, 'Sooner Film', eta: const Duration(minutes: 3)),
      ];
      await page.pump(tester);

      final sooner = find.bySemanticsLabel(
        RegExp(r'^Sooner Film, 50 percent, Ready in 3 min, 1 of 2$'),
      );
      final later = find.bySemanticsLabel(
        RegExp(r'^Later Film, 50 percent, Ready in 1 h 0 min, 2 of 2$'),
      );
      expect(sooner, findsOneWidget);
      expect(later, findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('^$_heading, 2 titles\$')),
        findsOneWidget,
      );
      for (final heading in [_heading, 'Torrents', 'Details']) {
        expect(
          tester.getSemantics(find.text(heading).first),
          isSemantics(label: heading, isHeader: true),
          reason: heading,
        );
      }
      final order = [
        _top(tester, find.text(_heading)),
        _top(tester, find.text('Torrents')),
        _top(tester, find.text('Downloading at 1.5 MiB/s')),
        _top(tester, find.text('Details')),
      ];
      expect(order, [...order]..sort());
      expect(
        tester.getTopLeft(sooner).dx,
        lessThan(tester.getTopLeft(later).dx),
      );
      expectColourNotAlone(tester);
      semantics.dispose();
      await page.stop(tester);
    });

    testWidgets('the line is read as one plain sentence', (tester) async {
      final semantics = tester.ensureSemantics();
      final page = await _Page.start(tester);
      await page.pump(tester);

      expect(find.bySemanticsLabel('2 downloading'), findsOneWidget);
      semantics.dispose();
      await page.stop(tester);
    });
  });

  for (final width in [360.0, 600.0, 1000.0, 1200.0]) {
    final margin = width < 600
        ? 16.0
        : width <= 840 + 48
        ? 24.0
        : (width - 840) / 2;
    for (final rtl in [false, true]) {
      for (final withRail in [true, false]) {
        testWidgets('the ${withRail ? 'rail' : 'line'}, the counts heading '
            'and Details start at the page edge, ${width.round()} dp '
            '${rtl ? 'right to left' : 'left to right'}', (tester) async {
          final page = await _Page.start(tester, size: Size(width, 3000));
          if (withRail) page.queue.items = [_film(page, 7, 'Arriving Film')];
          await page.pump(tester, rtl: rtl);

          final view = tester.getRect(_scrollable());
          double edge(Finder finder) {
            final rect = tester.getRect(finder.first);
            return rtl ? view.right - rect.right : rect.left - view.left;
          }

          expect(edge(find.text('Torrents')), margin);
          expect(edge(find.text('Details')), margin);
          if (withRail) {
            expect(edge(find.text(_heading)), margin);
            expect(edge(_card('Arriving Film')), margin);
          } else {
            expect(edge(find.text('2 downloading')), margin);
          }
          await page.stop(tester);
        });
      }
    }
  }

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    for (final withRail in [true, false]) {
      testWidgets('fits 320 dp from 100% to 300% text and is accessible, '
          '${withRail ? 'rail' : 'line'}, $name', (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = dark
            ? Brightness.dark
            : Brightness.light;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        final semantics = tester.ensureSemantics();
        final page = await _Page.start(tester, size: const Size(320, 3600));
        page.client.summaryValue = _summary(
          connection: ClientConnection.firewalled,
          freeSpace: 2147483648,
        );
        if (withRail) {
          page.queue.items = [
            _film(
              page,
              1,
              'A Very Long Title That Must Wrap Over All Of Its Lines',
              eta: const Duration(hours: 23, minutes: 59),
            ),
            _film(page, 2, 'Short'),
          ];
        }
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await page.pump(tester, trueBlack: black);

        for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          await tester.pumpAndSettle();
          final shown = tester.element(find.byType(ServicePage));
          final scaler = MediaQuery.of(shown).textScaler;
          expect(scaler.scale(10), closeTo(10 * scale, 0.001));
          expect(tester.takeException(), isNull, reason: '$scale');
          expect(_details(), findsOneWidget);
          if (_row('client-ratio').evaluate().isEmpty) await _open(tester);
          expect(_row('client-ratio'), findsOneWidget);

          if (withRail) {
            final title = find.descendant(
              of: _card('Short'),
              matching: find.text('Short'),
            );
            expect(title, findsWidgets);
            for (final element in title.evaluate()) {
              final paragraph = element.renderObject! as RenderParagraph;
              expect(paragraph.didExceedMaxLines, isFalse, reason: '$scale');
            }
          } else {
            final line = find.text('2 downloading');
            expect(line, findsOneWidget);
            for (final element in line.evaluate()) {
              final paragraph = element.renderObject! as RenderParagraph;
              expect(paragraph.didExceedMaxLines, isFalse, reason: '$scale');
            }
            expectTextFits(line);
          }
          final heading = find.text('Details');
          for (final element in heading.evaluate()) {
            final paragraph = element.renderObject! as RenderParagraph;
            expect(paragraph.didExceedMaxLines, isFalse, reason: '$scale');
          }
          expectTextFits(heading);
          expectTextFits(
            find.text('Firewalled: incoming connections may be blocked'),
          );
          expectTextFits(find.text('Share ratio 2.00'));
          expectTextFits(find.text('Low disk space: 2.0 GiB free'));
        }
        await expectAccessibleThroughout(
          tester,
          scrollable: _scrollable(),
          pages: 200,
          bothThemes: false,
        );
        semantics.dispose();
        await page.stop(tester);
      });
    }
  }
}

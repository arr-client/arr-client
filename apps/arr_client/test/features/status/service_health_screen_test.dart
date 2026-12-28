library;

import 'dart:async';

import 'package:arr_client/features/activity/queue/queue_controller.dart'
    show queuePollInterval;
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../app/navigation_test.dart' show open, usePhone;
import '../../app/support.dart';
import '../activity/queue/support.dart' show FakeQueue, entry;

class _ControlledQueue extends FakeQueue implements QueueControls {}

class _Spec {
  var issues = <HealthIssue>[];
  var disks = <DiskSpace>[];
  final queue = _ControlledQueue();
  ServiceFailure? failure;
  Completer<void>? gate;
  var reads = 0;
}

class _Health implements HealthProvider {
  _Health(this.spec);

  final _Spec spec;

  @override
  bool get providesDiskSpace => true;

  @override
  ServiceResult<List<HealthIssue>> health() async {
    spec.reads++;
    await spec.gate?.future;
    final failure = spec.failure;
    return failure == null ? Ok(spec.issues) : Err(failure);
  }

  @override
  ServiceResult<List<DiskSpace>> diskSpace() async => Ok(spec.disks);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Library extends FakeModule {
  _Library(super.id)
    : super(offers: const {CapabilityKind.health, CapabilityKind.queue});

  final specs = <String, _Spec>{};

  _Spec spec(String name) => specs.putIfAbsent(name, _Spec.new);

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final server = spec(context.instance.name);
    final Capability? found = switch (T) {
      const (HealthProvider) => _Health(server),
      const (QueueProvider) => server.queue,
      _ => null,
    };
    return found as T?;
  }
}

class _Client implements TorrentClientOverview {
  @override
  ServiceResult<ClientSummary> summary() async => Ok(
    ClientSummary(
      downloading: 1,
      completed: 0,
      stalled: 3,
      paused: 0,
      errored: 2,
      total: 1,
      downSpeed: 0,
      upSpeed: 0,
      downLimit: 0,
      upLimit: 0,
      connection: ClientConnection.connected,
      freeSpace: 0,
      allTimeDownloaded: 0,
      allTimeUploaded: 0,
      ratio: 1,
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Qbit extends FakeModule {
  _Qbit()
    : super(
        'qbittorrent',
        offers: const {CapabilityKind.downloadProgress},
        category: ModuleCategory.downloadClient,
      );

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (DownloadProgressProvider) => _Client(),
      _ => null,
    };
    return found as T?;
  }
}

GoRouter _router(WidgetTester tester) =>
    tester.widget<MaterialApp>(find.byType(MaterialApp)).routerConfig!
        as GoRouter;

String _location(WidgetTester tester) {
  final router = _router(tester);
  return router.routerDelegate.currentConfiguration.last.matchedLocation;
}

Future<void> _openPage(WidgetTester tester, {bool settled = true}) async {
  await open(tester, 'More');
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
  final entry = find.text('Service health');
  await tester.scrollUntilVisible(
    entry,
    100,
    scrollable: find.byType(Scrollable).last,
    maxScrolls: 200,
  );
  await tester.ensureVisible(entry);
  await tester.pumpAndSettle();
  await tester.tap(entry);
  if (settled) await tester.pumpAndSettle();
}

Future<void> _show(TestApp app, WidgetTester tester) async {
  await app.pump(tester);
  await settle(tester);
  await _openPage(tester);
  await tester.pumpAndSettle();
}

const _twoErrors = [
  HealthIssue(source: 'Indexers', level: HealthLevel.error, message: 'Down'),
  HealthIssue(
    source: 'Disk',
    level: HealthLevel.notice,
    message: 'Update ready',
  ),
];

void main() {
  late _Library films;
  late FakeModule attic;
  late FakeModule cellar;
  late _Qbit qbit;

  setUp(() {
    films = _Library('films');
    attic = FakeModule('attic', offers: {CapabilityKind.health})
      ..failure = const Unreachable();
    cellar = FakeModule('cellar', offers: {CapabilityKind.health})
      ..failure = const AuthFailed();
    qbit = _Qbit();
  });

  Future<TestApp> start(WidgetTester tester) =>
      TestApp.start(tester, modules: [films, attic, cellar, qbit]);

  testWidgets('is reached from Settings and says when no service is set up', (
    tester,
  ) async {
    usePhone(tester);
    final app = await start(tester);
    await _show(app, tester);

    expect(_location(tester), '/more/settings/service-health');
    expect(find.text('No services are set up.'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('keeps two services of one kind apart, each with its own '
      'problems', (tester) async {
    usePhone(tester, const Size(400, 2400));
    final app = await start(tester);
    await app.add(films, 'Films');
    await app.add(films, 'Shows');
    films.spec('Films').issues = _twoErrors;
    films.spec('Shows').queue.items = [
      entry(
        1,
        'Broken',
        status: QueueStatus.failed,
        trackedState: TrackedState.failed,
      ),
    ];
    films.spec('Shows').disks = const [
      DiskSpace(path: '/tv', free: 5000000000, total: 20000000000),
    ];
    await _show(app, tester);

    final filmsAt = tester.getTopLeft(find.text('Films')).dy;
    final showsAt = tester.getTopLeft(find.text('Shows')).dy;
    final down = tester.getTopLeft(find.text('Down')).dy;
    final alerts = tester
        .getTopLeft(find.text('1 download needs attention'))
        .dy;
    final disk = tester.getTopLeft(find.text('/tv')).dy;
    expect(filmsAt, lessThan(down));
    expect(down, lessThan(showsAt));
    expect(showsAt, lessThan(alerts));
    expect(showsAt, lessThan(disk));
    expect(find.text('No downloads need attention.'), findsOneWidget);
    expect(find.textContaining('Error'), findsOneWidget);
    expect(find.textContaining('Notice'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('says a service is signed out or not reachable, with the way '
      'on', (tester) async {
    usePhone(tester, const Size(400, 2400));
    final app = await start(tester);
    await app.add(attic, 'Attic');
    final cellarId = await app.add(cellar, 'Cellar');
    await _show(app, tester);

    expect(find.text('Not reachable'), findsOneWidget);
    expect(find.text('Signed out'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    await tester.tap(find.text('Sign in again'));
    await tester.pumpAndSettle();
    expect(_location(tester), '/services/$cellarId/edit');
    await app.stop(tester);
  });

  testWidgets('shows a failed read as a failure with Retry, never as no '
      'problems', (tester) async {
    usePhone(tester, const Size(400, 2400));
    final app = await start(tester);
    await app.add(films, 'Films');
    films.spec('Films').failure = const ServerError(statusCode: 500);
    await _show(app, tester);

    expect(find.text('No problems reported.'), findsNothing);
    expect(find.text('Retry'), findsWidgets);

    films.spec('Films').failure = null;
    await tester.tap(find.text('Retry').first);
    await tester.pumpAndSettle();
    expect(find.text('No problems reported.'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('shows a read in progress as loading, not as no problems', (
    tester,
  ) async {
    usePhone(tester, const Size(400, 2400));
    final semantics = tester.ensureSemantics();
    final app = await start(tester);
    await app.add(films, 'Films');
    final gate = films.spec('Films').gate = Completer<void>();
    await app.pump(tester);
    await settle(tester);
    await _openPage(tester, settled: false);
    await tester.pump();
    await tester.pump();

    expect(find.text('No problems reported.'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is LinearProgressIndicator &&
            widget.semanticsLabel == 'Loading from Films',
      ),
      findsOneWidget,
    );
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('No problems reported.'), findsOneWidget);
    semantics.dispose();
    await app.stop(tester);
  });

  testWidgets('lists torrent trouble from a download client', (tester) async {
    usePhone(tester, const Size(400, 2400));
    final app = await start(tester);
    await app.add(qbit, 'Torrents');
    await _show(app, tester);

    expect(find.text('2 torrents with an error'), findsOneWidget);
    expect(find.text('3 torrents are not moving'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('opens the queue from the downloads row', (tester) async {
    usePhone(tester, const Size(400, 2400));
    final app = await start(tester);
    await app.add(films, 'Films');
    films.spec('Films').queue.items = [
      entry(
        1,
        'Broken',
        status: QueueStatus.failed,
        trackedState: TrackedState.failed,
      ),
    ];
    await _show(app, tester);

    await tester.tap(find.text('1 download needs attention'));
    await tester.pumpAndSettle();
    expect(_location(tester), startsWith('/activity'));
    await app.stop(tester);
  });

  testWidgets('reads nothing more while another page is on top', (
    tester,
  ) async {
    usePhone(tester, const Size(400, 2400));
    final app = await start(tester);
    await app.add(films, 'Films');
    await _show(app, tester);
    final reads = films.spec('Films').reads;

    unawaited(_router(tester).push<void>('/search'));
    await tester.pumpAndSettle();
    expect(_location(tester), '/search');
    await tester.pump(queuePollInterval * 5);
    expect(films.spec('Films').reads, reads);
    await app.stop(tester);
  });

  testWidgets('does not say there are no problems when the latest read '
      'failed, nor show a read time while it runs', (tester) async {
    usePhone(tester, const Size(400, 2400));
    final app = await start(tester);
    await app.add(films, 'Films');
    await _show(app, tester);
    expect(find.text('No problems reported.'), findsOneWidget);
    expect(find.textContaining('Health read at'), findsOneWidget);

    final gate = films.spec('Films').gate = Completer<void>();
    films.spec('Films').failure = const ServerError(statusCode: 500);
    await tester.tap(find.byTooltip('Check again'));
    await tester.pump();
    await tester.pump();
    expect(find.text('No problems reported.'), findsNothing);
    expect(find.textContaining('Health read at'), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('No problems reported.'), findsNothing);
    expect(find.text('Retry'), findsWidgets);
    await app.stop(tester);
  });

  testWidgets('does not call an old queue clear', (tester) async {
    usePhone(tester, const Size(400, 2400));
    final app = await start(tester);
    await app.add(films, 'Films');
    await _show(app, tester);
    expect(find.text('No downloads need attention.'), findsOneWidget);

    films.spec('Films').queue.failure = const Unreachable();
    await tester.tap(find.byTooltip('Check again'));
    await tester.pumpAndSettle();

    expect(find.text('No downloads need attention.'), findsNothing);
    expect(find.text('The download queue is old.'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('offers a help link only for a web address', (tester) async {
    usePhone(tester, const Size(400, 2400));
    final app = await start(tester);
    await app.add(films, 'Films');
    films.spec('Films').issues = [
      HealthIssue(
        source: 'A',
        level: HealthLevel.warning,
        message: 'Safe one',
        helpUrl: Uri.parse('https://wiki.example.org/help'),
      ),
      HealthIssue(
        source: 'B',
        level: HealthLevel.warning,
        message: 'Script one',
        helpUrl: Uri.parse('javascript:alert(1)'),
      ),
      HealthIssue(
        source: 'C',
        level: HealthLevel.warning,
        message: 'Intent one',
        helpUrl: Uri.parse('intent://x#Intent;end'),
      ),
    ];
    await _show(app, tester);

    expect(find.byTooltip('Open help for: Safe one'), findsOneWidget);
    expect(find.byTooltip('Open help for: Script one'), findsNothing);
    expect(find.byTooltip('Open help for: Intent one'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('builds only the sections that are near the screen', (
    tester,
  ) async {
    useScreenSize(tester, 400, 640);
    final app = await start(tester);
    for (var index = 0; index < 40; index++) {
      await app.add(films, 'Server ${index.toString().padLeft(2, '0')}');
    }
    await _show(app, tester);

    expect(find.text('Server 00'), findsOneWidget);
    expect(find.text('Server 39'), findsNothing);
    expect(find.byType(ListTile).evaluate().length, lessThan(40));
    await app.stop(tester);
  });

  group('fits and reads', () {
    for (final scale in [for (var step = 4; step <= 12; step++) step / 4]) {
      const width = 320.0;
      testWidgets('at $width dp and ${scale * 100}% text', (tester) async {
        final semantics = tester.ensureSemantics();
        useScreenSize(tester, width, 640);
        useTextScale(tester, scale);
        final app = await start(tester);
        await app.add(attic, 'Attic');
        await app.add(cellar, 'Cellar');
        await app.add(films, 'Films');
        await app.add(films, 'Shows');
        await app.add(qbit, 'Torrents');
        films.spec('Films').issues = _twoErrors;
        films.spec('Shows').queue.items = [
          entry(
            1,
            'Broken',
            status: QueueStatus.failed,
            trackedState: TrackedState.failed,
          ),
        ];
        await _show(app, tester);

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, pages: 150);
        semantics.dispose();
        await app.stop(tester);
      });
    }
  });
}

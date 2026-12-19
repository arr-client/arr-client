library;

import 'dart:async';

import 'package:arr_client/features/activity/queue/queue_controller.dart'
    show queuePollInterval;
import 'package:arr_client/features/activity/queue/queue_view_controller.dart';
import 'package:arr_client/features/activity/queue/seen_alerts_controller.dart';
import 'package:arr_client/features/home/attention_band.dart';
import 'package:arr_client/features/home/home_body.dart';
import 'package:arr_client/features/home/home_data.dart';
import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../app/navigation_test.dart' show usePhone;
import '../../app/support.dart';
import '../activity/queue/support.dart' show FakeQueue, entry;

const _title = 'Needs attention';
const _clear = 'Everything is working';

class _ControlledQueue extends FakeQueue implements QueueControls {}

class _Spec {
  var issues = <HealthIssue>[];
  final queue = _ControlledQueue();
  ServiceFailure? failure;
  Completer<void>? gate;
}

class _Health implements HealthProvider {
  _Health(this.spec);

  final _Spec spec;

  @override
  bool get providesDiskSpace => false;

  @override
  ServiceResult<List<HealthIssue>> health() async {
    await spec.gate?.future;
    final failure = spec.failure;
    return failure == null ? Ok(spec.issues) : Err(failure);
  }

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

class _Board implements RequestOverview {
  _Board(this.instanceId, this.pending);

  final String instanceId;
  final int pending;

  @override
  ServiceResult<RequestBoard> board() async => Ok(
    RequestBoard(
      counts: RequestCounts(
        pending: pending,
        processing: 0,
        available: 0,
        declined: 0,
        failed: 0,
      ),
      scope: RequestScope.everyone,
    ),
  );

  @override
  Stream<RequestSend> get sends => const Stream.empty();

  @override
  ModuleRoute requestsRoute({
    RequestStateFilter? state,
    RequestScope? scope,
    int? counted,
  }) => ModuleRoute(instanceId: instanceId, path: 'seerr/requests');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Seerr extends FakeModule {
  _Seerr()
    : super(
        'seerr',
        offers: const {CapabilityKind.request},
        permissions: const {ServicePermission.manageRequests},
      );

  var pending = 3;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (RequestProvider) => _Board(context.instance.id, pending),
      _ => null,
    };
    return found as T?;
  }

  @override
  List<ModuleScreen> routes() => [
    ModuleScreen(
      path: 'seerr/requests',
      builder: (context, instance, parameters) =>
          const Scaffold(body: Text('The requests list')),
    ),
  ];
}

class _Client implements TorrentClientOverview {
  _Client(this.errored);

  final int errored;

  @override
  ServiceResult<ClientSummary> summary() async => Ok(
    ClientSummary(
      downloading: 1,
      completed: 0,
      stalled: 0,
      paused: 0,
      errored: errored,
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

  var errored = 2;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (DownloadProgressProvider) => _Client(errored),
      _ => null,
    };
    return found as T?;
  }
}

String _location(WidgetTester tester) {
  final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
  final router = app.routerConfig! as GoRouter;
  return router.routerDelegate.currentConfiguration.last.matchedLocation;
}

Finder _in(String what) =>
    find.descendant(of: find.byType(AttentionBand), matching: find.text(what));

Finder _row(String what) =>
    find.ancestor(of: _in(what), matching: find.byType(InkWell)).first;

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

Future<void> _show(TestApp app, WidgetTester tester) async {
  await app.pump(tester);
  await settle(tester);
  await tester.pumpAndSettle();
}

QueueItem _failed([int id = 1, String title = 'Broken']) => entry(
  id,
  title,
  status: QueueStatus.failed,
  trackedState: TrackedState.failed,
);

const _twoErrors = [
  HealthIssue(source: 'Indexers', level: HealthLevel.error, message: 'Down'),
  HealthIssue(source: 'Disk', level: HealthLevel.error, message: 'Full'),
];

void main() {
  late _Library films;
  late FakeModule attic;
  late FakeModule cellar;
  late _Seerr seerr;
  late _Qbit qbit;

  setUp(() {
    films = _Library('films');
    attic = FakeModule('attic', offers: {CapabilityKind.health})
      ..failure = const Unreachable();
    cellar = FakeModule('cellar', offers: {CapabilityKind.health})
      ..failure = const AuthFailed();
    seerr = _Seerr();
    qbit = _Qbit();
  });

  Future<TestApp> start(WidgetTester tester) =>
      TestApp.start(tester, modules: [films, attic, cellar, seerr, qbit]);

  group('with several services in mixed states', () {
    testWidgets('lists each cause in order, with words and icons', (
      tester,
    ) async {
      usePhone(tester, const Size(400, 1600));
      final app = await start(tester);
      await app.add(attic, 'Attic');
      await app.add(cellar, 'Cellar');
      await app.add(films, 'Films');
      await app.add(films, 'Shows');
      await app.add(films, 'Garden');
      await app.add(seerr, 'Requests');
      await app.add(qbit, 'Torrents');
      films.spec('Films').issues = _twoErrors;
      films.spec('Shows').queue.items = [_failed()];
      await _show(app, tester);

      expect(find.text(_title), findsOneWidget);
      expect(find.text(_clear), findsNothing);
      final shown = [
        'Cannot be reached',
        'Signed out',
        '2 health errors',
        '1 download needs attention',
        '2 torrents with an error',
      ];
      final tops = [for (final what in shown) tester.getTopLeft(_in(what)).dy];
      expect(tops, [...tops]..sort());
      expect(find.text('3 requests waiting for approval'), findsNothing);
      expect(find.text('1 more'), findsOneWidget);
      expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
      expect(find.byIcon(Icons.no_accounts_outlined), findsOneWidget);
      expect(find.byIcon(Icons.error), findsOneWidget);
      expect(find.byIcon(Icons.report_problem_outlined), findsOneWidget);
      expect(find.byIcon(Icons.dangerous_outlined), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Fix sign-in'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('opens the service page of the service with health errors, '
        'not another', (tester) async {
      usePhone(tester, const Size(400, 1600));
      final app = await start(tester);
      await app.add(attic, 'Attic');
      final filmsId = await app.add(films, 'Films');
      await app.add(films, 'Shows');
      films.spec('Films').issues = _twoErrors;
      films.spec('Shows').issues = const [
        HealthIssue(
          source: 'Indexers',
          level: HealthLevel.warning,
          message: 'Slow',
        ),
      ];
      await _show(app, tester);

      await tester.tap(_row('2 health errors'));
      await tester.pumpAndSettle();

      expect(_location(tester), '/service/$filmsId');
      await app.stop(tester);
    });

    testWidgets('opens the settings of the service that is signed out', (
      tester,
    ) async {
      usePhone(tester, const Size(400, 1600));
      final app = await start(tester);
      await app.add(attic, 'Attic');
      final cellarId = await app.add(cellar, 'Cellar');
      await _show(app, tester);

      await tester.tap(_row('Signed out'));
      await tester.pumpAndSettle();

      expect(_location(tester), '/services/$cellarId/edit');
      await app.stop(tester);
    });

    testWidgets('opens the service page of the service out of reach, and '
        'tries it again', (tester) async {
      usePhone(tester, const Size(400, 1600));
      final app = await start(tester);
      final atticId = await app.add(attic, 'Attic');
      await app.add(cellar, 'Cellar');
      await _show(app, tester);

      final probes = attic.probes;
      await tester.tap(find.text('Try again'));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(attic.probes, greaterThan(probes));

      await tester.tap(_row('Cannot be reached'));
      await tester.pumpAndSettle();
      expect(_location(tester), '/service/$atticId');
      await app.stop(tester);
    });

    testWidgets('opens the queue showing only the entries it counts', (
      tester,
    ) async {
      usePhone(tester, const Size(400, 1600));
      final app = await start(tester);
      await app.add(films, 'Films');
      await app.add(films, 'Shows');
      films.spec('Films').queue.items = [entry(1, 'Fine'), _failed()];
      films.spec('Shows').queue.items = [_failed(2, 'Broken too')];
      await _show(app, tester);
      expect(find.text('2 downloads need attention'), findsOneWidget);
      expect(find.text('Films, Shows'), findsOneWidget);

      await tester.tap(_row('2 downloads need attention'));
      await tester.pumpAndSettle();

      expect(_location(tester), '/activity');
      expect(_container(tester).read(queueViewProvider).filter.statuses, {
        QueueStatusFilter.warning,
      });
      expect(find.text('Fine'), findsNothing);
      expect(find.text('Broken'), findsOneWidget);
      expect(find.text('Broken too'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('opens the list of requests of the service that has them', (
      tester,
    ) async {
      usePhone(tester, const Size(400, 1600));
      final app = await start(tester);
      await app.add(seerr, 'Requests');
      await _show(app, tester);

      await tester.tap(_row('3 requests waiting for approval'));
      await tester.pumpAndSettle();

      expect(find.text('The requests list'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('opens the page of the client with errored torrents', (
      tester,
    ) async {
      usePhone(tester, const Size(400, 1600));
      final app = await start(tester);
      await app.add(qbit, 'Other client');
      final qbitId = await app.add(qbit, 'Torrents');
      await _show(app, tester);

      expect(_in('2 torrents with an error'), findsNWidgets(2));
      await tester.tap(_in('Torrents'));
      await tester.pumpAndSettle();

      expect(_location(tester), '/service/$qbitId');
      await app.stop(tester);
    });

    testWidgets('shows five rows, and the rest from a button', (tester) async {
      usePhone(tester, const Size(400, 1600));
      final app = await start(tester);
      await app.add(attic, 'Attic');
      await app.add(cellar, 'Cellar');
      await app.add(films, 'Films');
      await app.add(films, 'Shows');
      await app.add(seerr, 'Requests');
      await app.add(qbit, 'Torrents');
      films.spec('Films').issues = _twoErrors;
      films.spec('Shows').queue.items = [_failed()];
      await _show(app, tester);

      expect(find.text('3 requests waiting for approval'), findsNothing);
      await tester.tap(find.text('1 more'));
      await tester.pumpAndSettle();
      expect(
        _container(tester).read(homeViewProvider).value,
        HomeView.overview,
      );
      expect(find.text('3 requests waiting for approval'), findsNothing);

      await tester.tap(find.text('1 more'));
      await tester.pumpAndSettle();
      expect(find.text('3 requests waiting for approval'), findsOneWidget);
      expect(find.text('1 more'), findsNothing);
      expect(find.text('Show fewer'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('is on both views of Home', (tester) async {
      usePhone(tester, const Size(400, 1600));
      final app = await start(tester);
      await app.add(attic, 'Attic');
      await _show(app, tester);
      expect(find.text(_title), findsOneWidget);

      await tester.tap(find.text('Overview'));
      await tester.pumpAndSettle();

      expect(find.text(_title), findsOneWidget);
      expect(find.text('Cannot be reached'), findsOneWidget);
      await app.stop(tester);
    });
  });

  group('when nothing needs the user', () {
    testWidgets('says so with the time of the read, once all were read', (
      tester,
    ) async {
      usePhone(tester);
      final app = await start(tester);
      await app.add(films, 'Films');
      await app.add(films, 'Shows');
      await _show(app, tester);

      expect(find.textContaining(_clear), findsOneWidget);
      expect(find.textContaining('read at'), findsOneWidget);
      expect(find.text(_title), findsNothing);
      await app.stop(tester);
    });

    testWidgets('says Checking, not that all is well, while a service is '
        'still being tested', (tester) async {
      usePhone(tester);
      final gate = Completer<void>();
      films.gate = gate;
      final app = await start(tester);
      await app.add(films, 'Films');
      await app.pump(tester);
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Checking your services'), findsOneWidget);
      expect(find.textContaining(_clear), findsNothing);

      gate.complete();
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining(_clear), findsOneWidget);
      expect(find.text('Checking your services'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('is not all clear when one read of one service failed, and '
        'the others stay', (tester) async {
      usePhone(tester);
      final app = await start(tester);
      await app.add(films, 'Films');
      await app.add(films, 'Shows');
      films.spec('Films').failure = const ServerError(statusCode: 500);
      films.spec('Shows').issues = const [
        HealthIssue(source: 'Disk', level: HealthLevel.warning, message: 'Low'),
      ];
      await _show(app, tester);

      expect(find.textContaining(_clear), findsNothing);
      expect(find.text('Could not be read'), findsOneWidget);
      expect(find.text('1 health warning'), findsOneWidget);
      expect(find.byIcon(Icons.sync_problem), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('leaves a service that is not turned on out of it', (
      tester,
    ) async {
      usePhone(tester);
      final app = await start(tester);
      await app.add(attic, 'Attic', enabled: false);
      await app.add(films, 'Films');
      await _show(app, tester);

      expect(find.text('Cannot be reached'), findsNothing);
      expect(find.textContaining(_clear), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('is not there with no service at all', (tester) async {
      usePhone(tester);
      final app = await start(tester);
      await _show(app, tester);

      expect(find.text(_title), findsNothing);
      expect(find.textContaining(_clear), findsNothing);
      expect(find.text('Checking your services'), findsNothing);
      await app.stop(tester);
    });
  });

  testWidgets('works with one service', (tester) async {
    usePhone(tester);
    final app = await start(tester);
    await app.add(films, 'Films');
    films.spec('Films').issues = _twoErrors;
    await _show(app, tester);

    expect(find.text('2 health errors'), findsOneWidget);
    expect(find.text('1 more'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('changes with the profile', (tester) async {
    usePhone(tester);
    final app = await start(tester);
    await app.add(attic, 'Attic');
    final second = await app.addProfile('Other');
    await app.add(films, 'Quiet', profileId: second);
    await _show(app, tester);
    expect(find.text('Cannot be reached'), findsOneWidget);

    await app.services.preferences.setActiveProfile(second);
    await app.services.registry.refresh();
    await settle(tester);
    await tester.pumpAndSettle();

    expect(find.text('Cannot be reached'), findsNothing);
    expect(find.textContaining(_clear), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('announces once when what it says changes, not on a refresh', (
    tester,
  ) async {
    usePhone(tester, const Size(400, 1000));
    final semantics = tester.ensureSemantics();
    final app = await start(tester);
    await app.add(films, 'Films');
    await app.add(films, 'Shows');
    films.spec('Films').issues = _twoErrors;
    await _show(app, tester);

    SemanticsData band() =>
        tester.getSemantics(find.text(_title)).getSemanticsData();
    expect(band().label, 'Needs attention: 1 thing');
    expect(band().flagsCollection.isLiveRegion, isTrue);
    expect(band().flagsCollection.isHeader, isTrue);

    final container = _container(tester);
    await container.read(healthProvider.notifier).reload();
    await tester.pumpAndSettle();
    expect(band().label, 'Needs attention: 1 thing');

    films.spec('Shows').issues = const [
      HealthIssue(source: 'Disk', level: HealthLevel.warning, message: 'Low'),
    ];
    await container.read(healthProvider.notifier).reload();
    await tester.pumpAndSettle();
    expect(band().label, 'Needs attention: 2 things');
    semantics.dispose();
    await app.stop(tester);
  });

  testWidgets('a failed entry that is still importing needs attention, as on '
      'the tile, and is in the row', (tester) async {
    usePhone(tester);
    final app = await start(tester);
    await app.add(films, 'Films');
    films.spec('Films').queue.items = [
      entry(
        1,
        'Importing',
        status: QueueStatus.failed,
        trackedState: TrackedState.importing,
      ),
      _failed(2, 'Broken'),
    ];
    await _show(app, tester);

    expect(find.text('2 downloads need attention'), findsOneWidget);
    await app.stop(tester);
  });

  group('while it reads again', () {
    Finder clear() => find.textContaining(_clear);

    testWidgets('a failed read stays a row during the next read and after it', (
      tester,
    ) async {
      usePhone(tester);
      final app = await start(tester);
      await app.add(films, 'Films');
      films.spec('Films').failure = const ServerError(statusCode: 500);
      await _show(app, tester);
      expect(find.text('Could not be read'), findsOneWidget);

      final container = _container(tester);
      final gate = films.spec('Films').gate = Completer<void>();
      unawaited(container.read(healthProvider.notifier).reload());
      await tester.pump();
      await tester.pump();

      expect(clear(), findsNothing);
      expect(find.text('Could not be read'), findsOneWidget);

      gate.complete();
      await settle(tester);
      await tester.pumpAndSettle();
      expect(clear(), findsNothing);
      expect(find.text('Could not be read'), findsOneWidget);

      films.spec('Films').failure = null;
      films.spec('Films').gate = null;
      await container.read(healthProvider.notifier).reload();
      await tester.pumpAndSettle();
      expect(clear(), findsOneWidget);
      expect(find.text('Could not be read'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('a healthy service never reads as checking on a refresh', (
      tester,
    ) async {
      usePhone(tester);
      final app = await start(tester);
      await app.add(films, 'Films');
      await _show(app, tester);
      expect(clear(), findsOneWidget);

      final gate = films.spec('Films').gate = Completer<void>();
      unawaited(_container(tester).read(healthProvider.notifier).reload());
      await tester.pump();
      await tester.pump();

      expect(clear(), findsOneWidget);
      expect(find.text('Checking your services'), findsNothing);
      gate.complete();
      await settle(tester);
      await app.stop(tester);
    });

    testWidgets('the first check does not announce itself', (tester) async {
      usePhone(tester);
      final semantics = tester.ensureSemantics();
      final gate = Completer<void>();
      films.gate = gate;
      final app = await start(tester);
      await app.add(films, 'Films');
      await app.pump(tester);
      await tester.pump(const Duration(milliseconds: 50));

      final data = tester
          .getSemantics(find.text('Checking your services'))
          .getSemanticsData();
      expect(data.flagsCollection.isLiveRegion, isFalse);
      gate.complete();
      await settle(tester);
      semantics.dispose();
      await app.stop(tester);
    });
  });

  group('when what is shown may be old', () {
    testWidgets('a failed queue read is not read, whatever it held', (
      tester,
    ) async {
      usePhone(tester);
      final app = await start(tester);
      await app.add(films, 'Films');
      films.spec('Films').queue.items = [_failed()];
      await _show(app, tester);
      expect(find.text('1 download needs attention'), findsOneWidget);

      films.spec('Films').queue.failure = const ServerError(statusCode: 500);
      await tester.pump(queuePollInterval);
      await tester.pump();
      await tester.pump();

      expect(find.text('Could not be read'), findsOneWidget);
      expect(find.textContaining('download'), findsNothing);
      expect(find.textContaining(_clear), findsNothing);
      await app.stop(tester);
    });

    testWidgets('a queue that stopped being watched is not clear while it is '
        'read again', (tester) async {
      usePhone(tester);
      final app = await start(tester);
      await app.add(films, 'Films');
      films.spec('Films').queue.items = [_failed()];
      await _show(app, tester);
      expect(find.text('1 download needs attention'), findsOneWidget);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      films.spec('Films').queue.items = [];
      films.spec('Films').queue.readGate = Completer<void>();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      await tester.pump(attentionHoldFor + const Duration(seconds: 1));

      expect(find.textContaining(_clear), findsNothing);
      expect(find.text('1 download needs attention'), findsNothing);
      expect(find.text('Checking your services'), findsOneWidget);

      films.spec('Films').queue.readGate!.complete();
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining(_clear), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('a clear answer is not held against a failure that is new', (
      tester,
    ) async {
      usePhone(tester);
      final app = await start(tester);
      await app.add(films, 'Films');
      await app.add(films, 'Shows');
      await _show(app, tester);
      expect(find.textContaining(_clear), findsOneWidget);

      films.spec('Films').gate = Completer<void>();
      films.spec('Shows').queue.failure = const ServerError(statusCode: 500);
      unawaited(_container(tester).read(healthProvider.notifier).reload());
      await tester.pump(queuePollInterval);
      await tester.pump();
      await tester.pump();

      expect(find.text('Could not be read'), findsOneWidget);
      expect(find.textContaining(_clear), findsNothing);
      films.spec('Films').gate!.complete();
      await settle(tester);
      await app.stop(tester);
    });

    testWidgets(
      'a clear answer is held for a while, then says it is checking',
      (tester) async {
        usePhone(tester);
        final app = await start(tester);
        await app.add(films, 'Films');
        await _show(app, tester);

        films.spec('Films').gate = Completer<void>();
        unawaited(_container(tester).read(healthProvider.notifier).reload());
        await tester.pump();
        await tester.pump();
        expect(find.textContaining(_clear), findsOneWidget);

        await tester.pump(attentionHoldFor + const Duration(seconds: 1));
        expect(find.textContaining(_clear), findsNothing);
        expect(find.text('Checking your services'), findsOneWidget);

        films.spec('Films').gate!.complete();
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.textContaining(_clear), findsOneWidget);
        await app.stop(tester);
      },
    );
  });

  testWidgets(
    'entries marked as seen leave the downloads row, as in Activity',
    (tester) async {
      usePhone(tester);
      final app = await start(tester);
      final id = await app.add(films, 'Films');
      films.spec('Films').queue.items = [_failed(1), _failed(2, 'Other')];
      await _show(app, tester);
      expect(find.text('2 downloads need attention'), findsOneWidget);

      final container = _container(tester);
      final items = films.spec('Films').queue.items;
      await container
          .read(seenAlertsProvider.notifier)
          .markAll(QueueAlerts.marksOf({id: items}));
      await tester.pumpAndSettle();

      expect(find.textContaining('downloads need attention'), findsNothing);
      expect(find.textContaining('download needs attention'), findsNothing);
      expect(find.textContaining(_clear), findsOneWidget);
      await app.stop(tester);
    },
  );

  testWidgets('large text shows two rows and a button for the rest', (
    tester,
  ) async {
    useScreenSize(tester, 400, 900);
    useTextScale(tester, 2);
    final app = await start(tester);
    await app.add(attic, 'Attic');
    await app.add(cellar, 'Cellar');
    await app.add(films, 'Films');
    films.spec('Films').issues = _twoErrors;
    await _show(app, tester);

    expect(_in('Cannot be reached'), findsOneWidget);
    expect(_in('Signed out'), findsOneWidget);
    expect(_in('2 health errors'), findsNothing);
    expect(find.text('1 more'), findsOneWidget);
    await app.stop(tester);
  });

  group('fits and reads', () {
    for (final (width, scale) in [(320.0, 2.0), (320.0, 3.0), (400.0, 1.0)]) {
      for (final view in HomeView.values) {
        testWidgets('${view.name} at $width dp and ${scale * 100}% text', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          useScreenSize(tester, width, 640);
          useTextScale(tester, scale);
          final app = await start(tester);
          await app.add(attic, 'Attic');
          await app.add(cellar, 'Cellar');
          await app.add(films, 'Films');
          await app.add(films, 'Shows');
          await app.add(seerr, 'Requests');
          films.spec('Films').issues = _twoErrors;
          films.spec('Shows').queue.items = [_failed()];
          await _show(app, tester);
          if (view == HomeView.overview) {
            await tester.tap(find.text('Overview'));
            await tester.pumpAndSettle();
          }

          expect(tester.takeException(), isNull);
          expect(find.text(_title), findsOneWidget);
          await expectAccessibleThroughout(tester, pages: 150);
          semantics.dispose();
          await app.stop(tester);
        });
      }
    }

    testWidgets('the all clear line is readable in every theme', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      useScreenSize(tester, 320, 640);
      useTextScale(tester, 2);
      final app = await start(tester);
      await app.add(films, 'Films');
      await _show(app, tester);

      expect(find.textContaining(_clear), findsOneWidget);
      await expectAccessibleThroughout(tester, pages: 150);
      semantics.dispose();
      await app.stop(tester);
    });
  });
}

/// The recent and pending requests on Home (spec story 9).
library;

import 'dart:async';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/router.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart';
import '../activity/queue/support.dart' show step;

const _requester = {ServicePermission.requestMovies};
const _approver = {ServicePermission.manageRequests};

/// What one instance's server has.
class _Server {
  var requests = <MediaRequest>[];

  /// Titles by TMDB id; a title that is not here cannot be read.
  final titles = <int, String>{};

  /// Reading the list fails with this while set.
  ServiceFailure? failure;

  /// How the list was asked for, each time.
  final reads = <({bool pendingOnly, bool ownOnly})>[];

  var titleReads = 0;

  final sends = StreamController<RequestSend>.broadcast();

  void close() => unawaited(sends.close());
}

class _Requests implements RequestProvider {
  _Requests(this.server, this.instanceId, this.module);

  final _Server server;
  final String instanceId;
  final String module;

  @override
  Stream<RequestSend> get sends => server.sends.stream;

  @override
  ServiceResult<ResultPage<MediaRequest>> list({
    int page = 1,
    bool pendingOnly = false,
    bool ownOnly = false,
  }) async {
    server.reads.add((pendingOnly: pendingOnly, ownOnly: ownOnly));
    final failure = server.failure;
    return failure == null
        ? Ok(ResultPage(items: server.requests, page: 1, hasMore: false))
        : Err(failure);
  }

  @override
  ModuleRoute requestsRoute() =>
      ModuleRoute(instanceId: instanceId, path: '$module/requests');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Discovery implements DiscoveryProvider {
  _Discovery(this.server, this.instanceId, this.module);

  final _Server server;
  final String instanceId;
  final String module;

  @override
  ServiceResult<DiscoveryTitle> detail(DiscoveryRef ref) async {
    server.titleReads++;
    final name = server.titles[ref.tmdbId];
    if (name == null) return const Err(NotFound());
    return Ok(
      DiscoveryTitle(
        tmdbId: ref.tmdbId,
        mediaType: ref.mediaType,
        title: name,
        year: 2024,
        availability: Availability.unknown,
        availability4k: Availability.unknown,
      ),
    );
  }

  @override
  ModuleRoute detailRoute(DiscoveryTitle title) => ModuleRoute(
    instanceId: instanceId,
    path: '$module/titles/${title.tmdbId}',
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Module extends FakeModule {
  _Module(super.id, Set<ServicePermission> permissions)
    : super(
        offers: const {CapabilityKind.discovery, CapabilityKind.request},
        permissions: permissions,
        category: ModuleCategory.requests,
      );

  /// By instance name.
  final servers = <String, _Server>{};

  _Server server(String name) => servers.putIfAbsent(name, _Server.new);

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final found = server(context.instance.name);
    final Capability? made = switch (T) {
      const (RequestProvider) => _Requests(found, context.instance.id, id),
      const (DiscoveryProvider) => _Discovery(found, context.instance.id, id),
      _ => null,
    };
    return made as T?;
  }

  @override
  List<ModuleScreen> routes() => [
    ModuleScreen(
      path: '$id/requests',
      builder: (context, instance, parameters) => Scaffold(
        appBar: AppBar(),
        body: Text('Requests of ${instance.instance.name}'),
      ),
    ),
    ModuleScreen(
      path: '$id/titles/:tmdbId',
      builder: (context, instance, parameters) => Scaffold(
        appBar: AppBar(),
        body: Text('Title ${parameters['tmdbId']}'),
      ),
    ),
  ];
}

MediaRequest _request(
  int id, {
  RequestStatus status = RequestStatus.pending,
  Availability availability = Availability.pending,
  DiscoveryMediaType type = DiscoveryMediaType.movie,
  List<int> seasons = const [],
  bool is4k = false,
}) => MediaRequest(
  id: id,
  titleRef: DiscoveryRef(mediaType: type, tmdbId: 100 + id),
  requestedBy: const ServiceUser(id: 7, name: 'Sam'),
  status: status,
  availability: availability,
  seasons: seasons,
  is4k: is4k,
);

Future<TestApp> _pump(
  WidgetTester tester,
  List<(_Module, String)> instances, {
  Size size = const Size(400, 3000),
  double textScale = 1,
  DateTime Function()? clock,
  List<_Module> also = const [],
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // [also] are modules whose instances the test adds itself.
  final modules = {for (final (module, _) in instances) module, ...also};
  addTearDown(() {
    for (final module in modules) {
      for (final server in module.servers.values) {
        server.close();
      }
    }
  });
  final app = await TestApp.start(tester, modules: modules);
  for (final (module, name) in instances) {
    await app.add(module, name);
  }
  final router = createRouter(app.services.modules);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appServicesProvider.overrideWithValue(app.services),
        if (clock != null) clockProvider.overrideWithValue(clock),
      ],
      retry: (_, _) => null,
      child: MaterialApp.router(
        theme: ArrTheme.light(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        routerConfig: router,
      ),
    ),
  );
  await _answer(tester);
  return app;
}

// A progress indicator never settles, so only let things answer.
Future<void> _answer(WidgetTester tester) async {
  await settle(tester);
  await step(tester);
}

Finder _tile(String title) => find.widgetWithText(ListTile, title);

/// What Android sends while the user swipes back (predictive back).
Future<void> _backGesture(
  WidgetTester tester,
  String method, [
  double? progress,
]) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/backgesture',
    const StandardMethodCodec().encodeMethodCall(
      MethodCall(
        method,
        progress == null
            ? null
            : {
                'touchOffset': [5 + 300 * progress, 300.0],
                'progress': progress,
                'swipeEdge': 0,
              },
      ),
    ),
    (_) {},
  );
  await tester.pump();
}

/// A swipe back that has begun and shows what is underneath.
Future<void> _swipe(WidgetTester tester) async {
  await _backGesture(tester, 'startBackGesture', 0);
  await _backGesture(tester, 'updateBackGestureProgress', 0.5);
  await _answer(tester);
}

void main() {
  testWidgets('shows the user their own requests and how they stand', (
    tester,
  ) async {
    final module = _Module('wishes', _requester);
    final server = module.server('Wishes')
      ..requests = [
        _request(
          1,
          status: RequestStatus.approved,
          availability: Availability.processing,
        ),
        _request(
          2,
          type: DiscoveryMediaType.series,
          seasons: [2, 0, 1],
          is4k: true,
        ),
      ]
      ..titles.addAll({101: 'Arrival', 102: 'Severance'});
    final app = await _pump(tester, [(module, 'Wishes')]);

    expect(find.text('Your requests'), findsOneWidget);
    expect(find.text('Requests to approve'), findsNothing);
    expect(server.reads, [(pendingOnly: false, ownOnly: true)]);
    expect(
      find.descendant(
        of: _tile('Arrival'),
        matching: find.text('Approved · Processing'),
      ),
      findsOneWidget,
    );
    expect(find.text('2024 · 4K · Seasons Specials, 1, 2'), findsOneWidget);
    expect(find.text('Waiting for approval'), findsOneWidget);
    // Whose they are goes without saying.
    expect(find.textContaining('Requested by'), findsNothing);

    await tester.tap(_tile('Arrival'));
    await _answer(tester);
    expect(find.text('Title 101'), findsOneWidget);

    await app.stop(tester);
  });

  testWidgets('reads again once a request sent elsewhere is answered', (
    tester,
  ) async {
    final module = _Module('wishes', _requester);
    final server = module.server('Wishes')..titles[101] = 'Arrival';
    final app = await _pump(tester, [(module, 'Wishes')]);
    const title = DiscoveryRef(
      mediaType: DiscoveryMediaType.movie,
      tmdbId: 101,
    );

    server.sends.add((title: title, is4k: false, sending: true));
    await _answer(tester);
    expect(server.reads, hasLength(1));

    server.requests = [_request(1)];
    server.sends.add((title: title, is4k: false, sending: false));
    await _answer(tester);
    expect(server.reads, hasLength(2));
    expect(_tile('Arrival'), findsOneWidget);

    await app.stop(tester);
  });

  testWidgets('shows an approver what waits, and leads to the list', (
    tester,
  ) async {
    final module = _Module('wishes', _approver);
    final server = module.server('Wishes')
      ..requests = [for (var id = 1; id <= 7; id++) _request(id)]
      ..titles.addAll({for (var id = 1; id <= 7; id++) 100 + id: 'Title $id'});
    final app = await _pump(tester, [(module, 'Wishes')]);

    expect(find.text('Requests to approve'), findsOneWidget);
    expect(find.text('Your requests'), findsNothing);
    expect(server.reads, [(pendingOnly: true, ownOnly: false)]);
    expect(find.text('2024 · Requested by Sam'), findsNWidgets(5));
    expect(_tile('Title 5'), findsOneWidget);
    expect(_tile('Title 6'), findsNothing);
    // Only what is listed is read.
    expect(server.titleReads, 5);

    // What was decided there is gone on the way back.
    await tester.tap(_tile('Title 1'));
    await _answer(tester);
    expect(find.text('Requests of Wishes'), findsOneWidget);
    server.requests = [];
    await tester.pageBack();
    await _answer(tester);
    expect(find.text('No requests are waiting for approval.'), findsOneWidget);

    await tester.tap(find.text('See all requests'));
    await _answer(tester);
    expect(find.text('Requests of Wishes'), findsOneWidget);

    await app.stop(tester);
  });

  testWidgets('lists each service under what its identity does there', (
    tester,
  ) async {
    final mine = _Module('mine', _requester);
    final admin = _Module('admin', _approver);
    mine.server('Home')
      ..requests = [_request(1)]
      ..titles[101] = 'Arrival';
    admin.server('Family')
      ..requests = [_request(2)]
      ..titles[102] = 'Dune';
    admin.server('Friends').failure = const Unreachable();
    final app = await _pump(tester, [
      (mine, 'Home'),
      (admin, 'Family'),
      (admin, 'Friends'),
    ]);

    double top(Finder finder) => tester.getTopLeft(finder).dy;
    expect(top(find.text('Requests to approve')), lessThan(top(_tile('Dune'))));
    expect(top(_tile('Dune')), lessThan(top(find.text('Your requests'))));
    expect(top(find.text('Your requests')), lessThan(top(_tile('Arrival'))));
    // Several services are asked for approval, so each is named.
    expect(find.text('2024 · Requested by Sam · Family'), findsOneWidget);
    expect(find.text('See all requests in Family'), findsOneWidget);
    expect(find.text('See all requests in Friends'), findsOneWidget);
    expect(find.text('See all requests'), findsOneWidget);

    // The one that failed is retried by itself.
    expect(find.text('Retry'), findsOneWidget);
    final family = admin.server('Family').reads.length;
    admin.server('Friends').failure = null;
    await tester.tap(find.text('Retry'));
    await _answer(tester);
    expect(find.text('Retry'), findsNothing);
    expect(admin.server('Family').reads, hasLength(family));

    await app.stop(tester);
  });

  for (final (away, name) in const [
    (Duration(seconds: 1), 'at once'),
    (Duration(seconds: 11), 'after a while'),
  ]) {
    testWidgets('reads once on the way back $name', (tester) async {
      var now = DateTime(2026, 5, 4, 12);
      final module = _Module('wishes', _approver);
      final server = module.server('Wishes')
        ..requests = [_request(1)]
        ..titles[101] = 'Arrival';
      final app = await _pump(tester, [(module, 'Wishes')], clock: () => now);

      for (final way in ['Arrival', 'See all requests']) {
        final reads = server.reads.length;
        await tester.tap(find.text(way));
        await _answer(tester);
        expect(find.text('Requests of Wishes'), findsOneWidget);
        expect(server.reads, hasLength(reads));

        now = now.add(away);
        await tester.pageBack();
        await _answer(tester);
        expect(server.reads, hasLength(reads + 1), reason: way);
      }

      await app.stop(tester);
    });
  }

  for (final (away, name) in const [
    (Duration(seconds: 1), 'at once'),
    (Duration(seconds: 11), 'after a while'),
  ]) {
    for (final way in ['Arrival', 'See all requests']) {
      testWidgets('reads on the way back $name from $way, not on a swipe that '
          'is cancelled', (tester) async {
        var now = DateTime(2026, 5, 4, 12);
        final module = _Module('wishes', _approver);
        final server = module.server('Wishes')
          ..requests = [_request(1)]
          ..titles[101] = 'Arrival';
        final app = await _pump(tester, [(module, 'Wishes')], clock: () => now);
        final reads = server.reads.length;

        await tester.tap(find.text(way));
        await _answer(tester);
        now = now.add(away);
        await _swipe(tester);
        // Home shows underneath, and the user has not left the screen.
        expect(_tile('Arrival'), findsOneWidget);
        await _backGesture(tester, 'cancelBackGesture');
        await _answer(tester);
        expect(find.text('Requests of Wishes'), findsOneWidget);
        expect(server.reads, hasLength(reads));

        // Decided there, which nothing tells Home of.
        server.requests = [];
        await tester.pageBack();
        await _answer(tester);
        expect(server.reads, hasLength(reads + 1));
        expect(
          find.text('No requests are waiting for approval.'),
          findsOneWidget,
        );

        await app.stop(tester);
      });
    }

    testWidgets('reads once after a swipe back $name', (tester) async {
      var now = DateTime(2026, 5, 4, 12);
      final module = _Module('wishes', _approver);
      final server = module.server('Wishes')
        ..requests = [_request(1)]
        ..titles[101] = 'Arrival';
      final app = await _pump(tester, [(module, 'Wishes')], clock: () => now);
      final reads = server.reads.length;

      await tester.tap(_tile('Arrival'));
      await _answer(tester);
      now = now.add(away);
      server.requests = [];
      await _swipe(tester);
      expect(server.reads, hasLength(reads));
      await _backGesture(tester, 'commitBackGesture');
      await _answer(tester);

      expect(find.text('Requests of Wishes'), findsNothing);
      expect(server.reads, hasLength(reads + 1));
      expect(
        find.text('No requests are waiting for approval.'),
        findsOneWidget,
      );

      await app.stop(tester);
    });
  }

  testWidgets('reads on the way back from a screen left at once', (
    tester,
  ) async {
    final module = _Module('wishes', _approver);
    final server = module.server('Wishes')
      ..requests = [_request(1)]
      ..titles[101] = 'Arrival';
    final app = await _pump(tester, [(module, 'Wishes')]);
    final reads = server.reads.length;

    // Back before the screen has covered Home.
    await tester.tap(_tile('Arrival'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    server.requests = [];
    unawaited(tester.binding.handlePopRoute());
    await _answer(tester);

    expect(server.reads, hasLength(reads + 1));
    expect(find.text('No requests are waiting for approval.'), findsOneWidget);

    await app.stop(tester);
  });

  testWidgets('moves a service when what its identity may do changes', (
    tester,
  ) async {
    final module = _Module('wishes', _requester);
    final server = module.server('Wishes')
      ..requests = [_request(1)]
      ..titles[101] = 'Arrival';
    final app = await _pump(tester, [(module, 'Wishes')]);
    expect(find.text('Your requests'), findsOneWidget);

    // As a later probe finds it, with the instance otherwise as it was.
    Future<void> probed(Set<ServicePermission> permissions) async {
      final id = app.services.registry.scope!.instances.single.instance.id;
      final access = await app.services.profiles.instanceWithCredential(id);
      await app.services.profiles.recordProbe(
        access!,
        ProbeSnapshot(
          product: module.id,
          version: '1',
          capabilities: module.offers,
          permissions: permissions,
        ),
      );
      await app.services.registry.refresh();
      await _answer(tester);
    }

    await probed(_approver);
    expect(find.text('Requests to approve'), findsOneWidget);
    expect(find.text('Your requests'), findsNothing);
    expect(server.reads.last, (pendingOnly: true, ownOnly: false));
    expect(_tile('Arrival'), findsOneWidget);

    await probed(_requester);
    expect(find.text('Your requests'), findsOneWidget);
    expect(find.text('Requests to approve'), findsNothing);
    expect(server.reads.last, (pendingOnly: false, ownOnly: true));

    await app.stop(tester);
  });

  testWidgets('reads a title anew after its instance is edited', (
    tester,
  ) async {
    final module = _Module('wishes', _requester);
    final server = module.server('Wishes')
      ..requests = [_request(1)]
      ..titles[101] = 'Arrival';
    final app = await _pump(tester, [(module, 'Wishes')]);
    expect(_tile('Arrival'), findsOneWidget);

    // As if the instance now pointed at another server.
    server.titles[101] = 'Dune';
    final id = app.services.registry.scope!.instances.single.instance.id;
    await app.services.profiles.updateInstance(
      id,
      InstanceDraft(
        name: 'Wishes',
        serviceType: module.id,
        url: Uri.parse('http://other.invalid/'),
        authKind: AuthKind.apiKey,
        probe: module.snapshot,
      ),
      credential: const Credential(apiKey: 'zq-key-9876543210'),
    );
    await app.services.registry.refresh();
    await _answer(tester);

    expect(_tile('Dune'), findsOneWidget);
    expect(_tile('Arrival'), findsNothing);

    await app.stop(tester);
  });

  testWidgets('shows only the requests of the active profile', (tester) async {
    final mine = _Module('mine', _requester);
    final admin = _Module('admin', _approver);
    mine.server('Wishes')
      ..requests = [_request(1)]
      ..titles[101] = 'Arrival';
    final other = admin.server('Elsewhere')
      ..requests = [_request(2)]
      ..titles[102] = 'Dune';
    final app = await _pump(tester, [(mine, 'Wishes')], also: [admin]);
    final first = await app.activeProfile;
    final second = await app.addProfile('Away');
    await app.add(admin, 'Elsewhere', profileId: second);
    await _answer(tester);
    expect(_tile('Arrival'), findsOneWidget);
    expect(other.reads, isEmpty);

    await app.services.registry.switchTo(second);
    await _answer(tester);
    expect(find.text('Requests to approve'), findsOneWidget);
    expect(find.text('Your requests'), findsNothing);
    expect(_tile('Dune'), findsOneWidget);
    expect(_tile('Arrival'), findsNothing);

    await app.services.registry.switchTo(first);
    await _answer(tester);
    expect(find.text('Your requests'), findsOneWidget);
    expect(find.text('Requests to approve'), findsNothing);
    expect(_tile('Arrival'), findsOneWidget);
    expect(_tile('Dune'), findsNothing);

    await app.stop(tester);
  });

  testWidgets('shows nothing about requests to who may not make or see any', (
    tester,
  ) async {
    final module = _Module('wishes', const {ServicePermission.viewIssues});
    final server = module.server('Wishes');
    final app = await _pump(tester, [(module, 'Wishes')]);

    expect(find.text('Services'), findsOneWidget);
    expect(find.text('Your requests'), findsNothing);
    expect(find.text('Requests to approve'), findsNothing);
    expect(server.reads, isEmpty);

    await app.stop(tester);
  });

  testWidgets('does not say there are none where it could not read them', (
    tester,
  ) async {
    final module = _Module('wishes', _requester);
    module.server('Wishes').failure = const Unreachable();
    final app = await _pump(tester, [(module, 'Wishes')]);

    expect(find.text('Your requests'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('You have not requested anything yet.'), findsNothing);

    module.server('Wishes').failure = null;
    await tester.tap(find.text('Retry'));
    await _answer(tester);
    expect(find.text('You have not requested anything yet.'), findsOneWidget);

    await app.stop(tester);
  });

  testWidgets('names a title it cannot read, and tries again on a refresh', (
    tester,
  ) async {
    final module = _Module('wishes', _requester);
    final server = module.server('Wishes')..requests = [_request(1)];
    final app = await _pump(tester, [(module, 'Wishes')]);

    expect(_tile('Movie, TMDB 101'), findsOneWidget);
    // Without the title the list is where it leads.
    await tester.tap(_tile('Movie, TMDB 101'));
    await _answer(tester);
    expect(find.text('Requests of Wishes'), findsOneWidget);

    server.titles[101] = 'Arrival';
    await tester.pageBack();
    await _answer(tester);
    expect(_tile('Arrival'), findsOneWidget);

    // One that was read is not read again.
    final reads = server.titleReads;
    final lists = server.reads.length;
    unawaited(
      tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
    );
    await _answer(tester);
    await _answer(tester);
    expect(server.reads.length, greaterThan(lists));
    expect(server.titleReads, reads);

    await app.stop(tester);
  });

  testWidgets('fits large text on a narrow screen with targets to tap', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final module = _Module('wishes', _approver);
    module.server('Wishes')
      ..requests = [
        _request(1, type: DiscoveryMediaType.series, seasons: [1, 2, 3]),
      ]
      ..titles[101] = 'A series with a very long name that has to wrap';
    final app = await _pump(
      tester,
      [(module, 'Wishes')],
      size: const Size(320, 3000),
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

    semantics.dispose();
    await app.stop(tester);
  });
}

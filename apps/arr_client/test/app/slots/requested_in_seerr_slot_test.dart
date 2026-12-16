library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../features/activity/queue/support.dart';
import '../support.dart';

const unread = 'Seerr could not be read';

class FakeLookup implements RequestLookup {
  FakeLookup(this.name);

  final String name;

  final reads = <DiscoveryRef>[];

  final known = <DiscoveryRef, TitleRequests>{};

  ServiceFailure? failure;

  Error? error;

  Completer<void>? gate;

  @override
  ServiceResult<TitleRequests> requestsOf(DiscoveryRef ref) async {
    reads.add(ref);
    await gate?.future;
    if (error case final error?) throw error;
    if (failure case final failure?) return Err(failure);
    return Ok(
      known[ref] ??
          TitleRequests(
            ref: ref,
            availability: Availability.unknown,
            availability4k: Availability.unknown,
          ),
    );
  }

  @override
  Widget requestLines(TitleRequests found, {String? service}) => Text(
    'Line ${found.entries.first.requester} ${found.entries.first.status.name}'
    '${service == null ? '' : ' on $service'}',
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class SeerrModule extends FakeModule {
  SeerrModule()
    : super(
        'seerr',
        offers: {CapabilityKind.request},
        category: ModuleCategory.requests,
      );

  final services = <String, FakeLookup>{};

  FakeLookup of(String name) =>
      services.putIfAbsent(name, () => FakeLookup(name));

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (RequestProvider) => of(context.instance.name),
      _ => null,
    };
    return found as T?;
  }
}

class DetailModule extends FakeModule {
  DetailModule() : super('films', offers: {CapabilityKind.library});

  @override
  List<ModuleScreen> routes() => [
    ModuleScreen(
      path: 'films/detail/:kind/:itemId',
      builder: (context, instance, parameters) {
        final item = ItemRef(
          instanceId: instance.instance.id,
          kind: MediaKind.values.byName(parameters['kind']!),
          remoteId: int.parse(parameters['itemId']!),
        );
        return Scaffold(
          appBar: AppBar(
            actions: [
              Builder(
                builder: (context) => IconButton(
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Refresh',
                  onPressed: () => DetailSlotScope.refresh(context, item),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              const Text('The page'),
              DetailSlot(
                DetailSlotName.requestedInSeerr,
                item: item,
                tmdbId: int.tryParse(parameters['tmdb'] ?? ''),
              ),
              const Text('The end'),
            ],
          ),
        );
      },
    ),
  ];
}

const _movie = DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: 603);
const _show = DiscoveryRef(mediaType: DiscoveryMediaType.series, tmdbId: 1399);

TitleRequests _requested(
  DiscoveryRef ref, {
  String by = 'Ada',
  RequestStatus status = RequestStatus.pending,
}) => TitleRequests(
  ref: ref,
  availability: Availability.pending,
  availability4k: Availability.unknown,
  entries: [TitleRequestEntry(status: status, is4k: false, requester: by)],
);

void main() {
  late DetailModule films;
  late SeerrModule seerr;
  late TestApp app;

  Future<void> start(
    WidgetTester tester, {
    List<String> seerrs = const ['Seerr'],
    Size size = const Size(400, 800),
  }) async {
    useScreen(tester, size);
    films = DetailModule();
    seerr = SeerrModule();
    app = await TestApp.start(tester, modules: [films, seerr]);
    await app.add(films, 'Films');
    for (final name in seerrs) {
      await app.add(seerr, name);
    }
    await app.pump(tester);
    await go(tester, 'More');
  }

  String idOf(String name) => app.services.registry.scope!.instances
      .firstWhere((active) => active.instance.name == name)
      .instance
      .id;

  Future<void> open(
    WidgetTester tester,
    MediaKind kind,
    int id, {
    int? tmdb,
  }) async {
    unawaited(
      app.services.navigator.router!.push<void>(
        '/instances/${idOf('Films')}/films/detail/${kind.name}/$id'
        '${tmdb == null ? '' : '?tmdb=$tmdb'}',
      ),
    );
    await step(tester);
  }

  testWidgets('says who requested a movie and shows what Seerr draws', (
    tester,
  ) async {
    await start(tester);
    seerr.of('Seerr').known[_movie] = _requested(_movie);

    await open(tester, MediaKind.movie, 7, tmdb: 603);

    expect(find.text('Line Ada pending'), findsOneWidget);
    expect(seerr.of('Seerr').reads, [_movie]);
    await app.stop(tester);
  });

  testWidgets('asks Seerr for a series by its TMDB id as a series', (
    tester,
  ) async {
    await start(tester);
    seerr.of('Seerr').known[_show] = _requested(_show, by: 'Grace');

    await open(tester, MediaKind.series, 5, tmdb: 1399);

    expect(find.text('Line Grace pending'), findsOneWidget);
    expect(seerr.of('Seerr').reads, [_show]);
    await app.stop(tester);
  });

  testWidgets('shows nothing for a title that was not requested', (
    tester,
  ) async {
    await start(tester);
    seerr.of('Seerr').known[_movie] = _requested(_movie);

    await open(tester, MediaKind.movie, 8, tmdb: 604);

    expect(find.textContaining('Line'), findsNothing);
    expect(find.text(unread), findsNothing);
    expect(find.text('The end'), findsOneWidget);
    expect(seerr.of('Seerr').reads, [
      const DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: 604),
    ]);
    await app.stop(tester);
  });

  testWidgets('reads nothing for a series without a TMDB id', (tester) async {
    await start(tester);
    seerr.of('Seerr').known[_show] = _requested(_show);

    await open(tester, MediaKind.series, 5);

    expect(find.textContaining('Line'), findsNothing);
    expect(find.text(unread), findsNothing);
    expect(seerr.of('Seerr').reads, isEmpty);
    await app.stop(tester);
  });

  testWidgets('reads nothing for a TMDB id that is not positive', (
    tester,
  ) async {
    await start(tester);

    await open(tester, MediaKind.movie, 7, tmdb: 0);

    expect(seerr.of('Seerr').reads, isEmpty);
    expect(find.text(unread), findsNothing);
    await app.stop(tester);
  });

  testWidgets('reads nothing for an episode', (tester) async {
    await start(tester);

    await open(tester, MediaKind.episode, 5, tmdb: 1399);

    expect(seerr.of('Seerr').reads, isEmpty);
    await app.stop(tester);
  });

  testWidgets('shows nothing and reads nothing when no Seerr is set up', (
    tester,
  ) async {
    await start(tester, seerrs: const []);

    await open(tester, MediaKind.movie, 7, tmdb: 603);

    expect(find.text(unread), findsNothing);
    expect(find.text('The end'), findsOneWidget);
    expect(seerr.services, isEmpty);
    await app.stop(tester);
  });

  testWidgets('says Seerr could not be read, keeps the page and reads again '
      'on retry', (tester) async {
    await start(tester);
    final server = seerr.of('Seerr')
      ..known[_movie] = _requested(_movie)
      ..failure = const ServerError(statusCode: 500);

    await open(tester, MediaKind.movie, 7, tmdb: 603);

    expect(find.text(unread), findsOneWidget);
    expect(find.text('The page'), findsOneWidget);
    expect(find.text('The end'), findsOneWidget);

    server.failure = null;
    await tester.tap(find.text('Retry'));
    await step(tester);

    expect(find.text(unread), findsNothing);
    expect(find.text('Line Ada pending'), findsOneWidget);
    expect(server.reads, hasLength(2));
    await app.stop(tester);
  });

  testWidgets('says Seerr could not be read when the read throws', (
    tester,
  ) async {
    await start(tester);
    seerr.of('Seerr').error = ArgumentError('broken');

    await open(tester, MediaKind.movie, 7, tmdb: 603);

    expect(find.text(unread), findsOneWidget);
    expect(find.text('The end'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await app.stop(tester);
  });

  testWidgets('does not call a title Seerr does not know unreadable', (
    tester,
  ) async {
    await start(tester);
    seerr.of('Seerr').failure = const NotFound();

    await open(tester, MediaKind.movie, 7, tmdb: 603);

    expect(find.text(unread), findsNothing);
    expect(find.textContaining('Line'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('shows the first Seerr that knows the title, named, asking all '
      'at once', (tester) async {
    await start(tester, seerrs: const ['First', 'Second', 'Third']);
    seerr.of('Second').known[_movie] = _requested(_movie, by: 'Second one');
    seerr.of('Third').known[_movie] = _requested(_movie, by: 'Third one');

    await open(tester, MediaKind.movie, 7, tmdb: 603);

    expect(find.text('Line Second one pending on Second'), findsOneWidget);
    expect(find.textContaining('Third one'), findsNothing);
    expect(seerr.of('First').reads, [_movie]);
    expect(seerr.of('Second').reads, [_movie]);
    expect(seerr.of('Third').reads, [_movie]);
    await app.stop(tester);
  });

  testWidgets('a slow Seerr does not delay a fast one, and the earlier one '
      'wins when it answers', (tester) async {
    await start(tester, seerrs: const ['First', 'Second']);
    seerr.of('First')
      ..gate = Completer<void>()
      ..known[_movie] = _requested(_movie, by: 'First one');
    seerr.of('Second').known[_movie] = _requested(_movie, by: 'Second one');

    await open(tester, MediaKind.movie, 7, tmdb: 603);

    expect(find.text('Line Second one pending on Second'), findsOneWidget);
    expect(find.text(unread), findsNothing);

    seerr.of('First').gate!.complete();
    await step(tester);

    expect(find.text('Line First one pending on First'), findsOneWidget);
    expect(find.textContaining('Second one'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('shows nothing while a Seerr is still being asked, and the '
      'unread line when it times out', (tester) async {
    await start(tester, seerrs: const ['First', 'Second']);
    seerr.of('First').gate = Completer<void>();

    await open(tester, MediaKind.movie, 7, tmdb: 603);
    await tester.pump(RequestLookup.readTimeout - const Duration(seconds: 1));

    expect(find.text(unread), findsNothing);
    expect(find.text('The end'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await step(tester);

    expect(find.text(unread), findsOneWidget);
    expect(find.text('The end'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('a timed out Seerr does not hide what another knows', (
    tester,
  ) async {
    await start(tester, seerrs: const ['First', 'Second']);
    seerr.of('First').gate = Completer<void>();
    seerr.of('Second').known[_movie] = _requested(_movie);

    await open(tester, MediaKind.movie, 7, tmdb: 603);
    await tester.pump(RequestLookup.readTimeout + const Duration(seconds: 1));
    await step(tester);

    expect(find.text('Line Ada pending on Second'), findsOneWidget);
    expect(find.text(unread), findsNothing);
    await app.stop(tester);
  });

  testWidgets('shows what a second Seerr knows when the first cannot be '
      'read', (tester) async {
    await start(tester, seerrs: const ['First', 'Second']);
    seerr.of('First').failure = const ServerError(statusCode: 502);
    seerr.of('Second').known[_movie] = _requested(_movie);

    await open(tester, MediaKind.movie, 7, tmdb: 603);

    expect(find.text('Line Ada pending on Second'), findsOneWidget);
    expect(find.text(unread), findsNothing);
    await app.stop(tester);
  });

  testWidgets('says Seerr could not be read when one cannot be read and no '
      'other knows the title', (tester) async {
    await start(tester, seerrs: const ['First', 'Second']);
    seerr.of('First').failure = const ServerError(statusCode: 502);

    await open(tester, MediaKind.movie, 7, tmdb: 603);

    expect(find.text(unread), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('keeps the line while the page is refreshed and while Retry '
      'reads again', (tester) async {
    await start(tester);
    final server = seerr.of('Seerr')..known[_movie] = _requested(_movie);

    await open(tester, MediaKind.movie, 7, tmdb: 603);
    expect(find.text('Line Ada pending'), findsOneWidget);

    server.gate = Completer<void>();
    await tester.tap(find.byTooltip('Refresh'));
    await step(tester);

    expect(server.reads, hasLength(2));
    expect(find.text('Line Ada pending'), findsOneWidget);

    server.known[_movie] = _requested(_movie, by: 'Grace');
    server.gate!.complete();
    await step(tester);

    expect(find.text('Line Grace pending'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('keeps the unread line while Retry reads again', (tester) async {
    await start(tester);
    final server = seerr.of('Seerr')
      ..failure = const ServerError(statusCode: 500);

    await open(tester, MediaKind.movie, 7, tmdb: 603);
    expect(find.text(unread), findsOneWidget);

    server
      ..failure = null
      ..gate = Completer<void>();
    await tester.tap(find.text('Retry'));
    await step(tester);

    expect(find.text(unread), findsOneWidget);
    server.gate!.complete();
    await step(tester);
    expect(find.text(unread), findsNothing);
    await app.stop(tester);
  });

  testWidgets('reads again when the page is refreshed', (tester) async {
    await start(tester);
    final server = seerr.of('Seerr');

    await open(tester, MediaKind.movie, 7, tmdb: 603);
    expect(find.textContaining('Line'), findsNothing);

    server.known[_movie] = _requested(_movie, status: RequestStatus.approved);
    await tester.tap(find.byTooltip('Refresh'));
    await step(tester);

    expect(find.text('Line Ada approved'), findsOneWidget);
    expect(server.reads, hasLength(2));
    await app.stop(tester);
  });

  for (final scale in [1.0, 2.0, 3.0]) {
    for (final trueBlack in [false, true]) {
      testWidgets('the unread line fits 320 dp at ${scale * 100}% text'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final semantics = tester.ensureSemantics();
        await start(tester, size: const Size(320, 640));
        await app.services.preferences.setTrueBlack(trueBlack);
        seerr.of('Seerr').failure = const ServerError(statusCode: 500);

        await open(tester, MediaKind.movie, 7, tmdb: 603);

        expect(find.text(unread), findsOneWidget);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
        semantics.dispose();
        await app.stop(tester);
      });
    }
  }
}

/// Request status and the request action in the app-wide search (spec stories
/// 3 and 9).
library;

import 'dart:async';

import 'package:arr_client/features/search/search_poster.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/navigation_test.dart' show usePhone;
import '../../app/support.dart';
import 'search_screen_test.dart' show SearchModule, Server, step, typeAndWait;

const _all = {
  ServicePermission.requestMovies,
  ServicePermission.requestSeries,
  ServicePermission.request4kMovies,
  ServicePermission.request4kSeries,
};

/// A request service's title; the server has a record of it if [mediaId].
DiscoveryTitle _title({
  int tmdb = 1,
  int? mediaId,
  DiscoveryMediaType type = DiscoveryMediaType.movie,
  Availability availability = Availability.unknown,
  Availability availability4k = Availability.unknown,
  RequestStatus? status,
  RequestStatus? status4k,
}) => DiscoveryTitle(
  tmdbId: tmdb,
  mediaId: mediaId,
  mediaType: type,
  title: 'Alien',
  availability: availability,
  availability4k: availability4k,
  requestStatus: status,
  requestStatus4k: status4k,
);

/// What one request service holds.
class _Wishes {
  /// What a search finds.
  var found = _title();

  /// What the title's own record says.
  var own = _title();

  /// How a read of the record goes instead.
  ServiceFailure? failure;

  /// A read of the record started now waits for this, and then answers with
  /// what [own] and [failure] were when it started.
  Completer<void>? gate;

  /// A search waits for this.
  Completer<void>? searchGate;

  /// The requests sent, as the request screen would send them.
  final sends = StreamController<RequestSend>.broadcast();

  /// The records read.
  final reads = <DiscoveryRef>[];

  void close() => unawaited(sends.close());
}

class _Discovery implements DiscoveryProvider {
  _Discovery(this.wishes, this.instanceId);

  final _Wishes wishes;
  final String instanceId;

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> search(
    String term, {
    int page = 1,
  }) async {
    await wishes.searchGate?.future;
    return Ok(ResultPage(items: [wishes.found], page: 1, hasMore: false));
  }

  @override
  ServiceResult<DiscoveryTitle> detail(DiscoveryRef ref) async {
    wishes.reads.add(ref);
    final (gate, own, failure) = (wishes.gate, wishes.own, wishes.failure);
    await gate?.future;
    return failure == null ? Ok(own) : Err(failure);
  }

  @override
  ModuleRoute detailRoute(DiscoveryTitle title) => ModuleRoute(
    instanceId: instanceId,
    path: 'requests/items/${title.tmdbId}',
    query: {'from': 'detail'},
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Requests implements RequestProvider {
  _Requests(this.wishes, this.instanceId);

  final _Wishes wishes;
  final String instanceId;

  @override
  Stream<RequestSend> get sends => wishes.sends.stream;

  // Home, below the search, lists the requests.
  @override
  ServiceResult<ResultPage<MediaRequest>> list({
    int page = 1,
    bool pendingOnly = false,
    bool ownOnly = false,
  }) async => const Ok(ResultPage(items: [], page: 1, hasMore: false));

  @override
  ModuleRoute requestsRoute() =>
      ModuleRoute(instanceId: instanceId, path: 'requests/items/requests');

  @override
  ModuleRoute requestRoute(DiscoveryTitle title, {required bool is4k}) =>
      ModuleRoute(
        instanceId: instanceId,
        path: 'requests/items/${title.tmdbId}',
        query: {'from': is4k ? 'request4k' : 'request'},
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Module extends FakeModule {
  _Module(this.servers, {super.permissions = _all, bool requests = true})
    : super(
        'requests',
        offers: {
          CapabilityKind.discovery,
          if (requests) CapabilityKind.request,
        },
      );

  final Map<String, _Wishes> servers;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final wishes = servers.putIfAbsent(context.instance.name, _Wishes.new);
    final Capability? found = switch (T) {
      const (DiscoveryProvider) => _Discovery(wishes, context.instance.id),
      const (RequestProvider) => _Requests(wishes, context.instance.id),
      _ => null,
    };
    return found as T?;
  }
}

/// A running app with the request services [names] and, if [library], a movie
/// server that finds the same title.
class _App {
  _App._(this.app, this.servers, this.films, this.filmsId);

  final TestApp app;
  final Map<String, _Wishes> servers;
  final Map<String, Server> films;
  final String? filmsId;

  _Wishes get wishes => servers['Wishes']!;

  static Future<_App> start(
    WidgetTester tester, {
    Set<ServicePermission> permissions = _all,
    bool requests = true,
    bool library = false,
    List<String> names = const ['Wishes'],
    Size size = const Size(400, 800),
  }) async {
    usePhone(tester, size);
    final servers = {for (final name in names) name: _Wishes()};
    final films = <String, Server>{};
    final movies = SearchModule('movies', films);
    final wishes = _Module(
      servers,
      permissions: permissions,
      requests: requests,
    );
    final app = await TestApp.start(tester, modules: [movies, wishes]);
    final filmsId = library ? await app.add(movies, 'Films') : null;
    for (final name in names) {
      await app.add(wishes, name);
    }
    await app.pump(tester);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    return _App._(app, servers, films, filmsId);
  }

  Future<void> search(WidgetTester tester, [String term = 'alien']) async {
    await typeAndWait(tester, term);
    if (filmsId case final id?) {
      films['Films']!.answer([
        AddCandidate(
          kind: MediaKind.movie,
          title: 'Alien',
          externalIds: const ExternalIds(tmdbId: 1),
          sourceByInstance: {
            id: {'tmdbId': 1},
          },
        ),
      ]);
    }
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    app.services.navigator.router!.pop();
    await tester.pumpAndSettle();
  }

  Future<void> stop(WidgetTester tester) async {
    await app.stop(tester);
    for (final wishes in servers.values) {
      wishes.close();
    }
  }
}

final _request = find.widgetWithText(OutlinedButton, 'Request');
final _request4k = find.widgetWithText(OutlinedButton, 'Request in 4K');
Finder _progress(String label) => find.byWidgetPredicate(
  (widget) =>
      widget is LinearProgressIndicator && widget.semanticsLabel == label,
);

final _reading = _progress('Reading the request status');
final _sending = _progress('Sending the request');
final _details = find.widgetWithText(TextButton, 'Details in Wishes');

bool _enabled(WidgetTester tester, Finder button) =>
    tester.widget<ButtonStyleButton>(button).onPressed != null;

void main() {
  testWidgets('a merged result shows each variant and offers add and request', (
    tester,
  ) async {
    final app = await _App.start(tester, library: true);
    app.wishes
      ..found = _title(mediaId: 10, availability: Availability.processing)
      ..own = _title(
        mediaId: 10,
        availability: Availability.processing,
        status: RequestStatus.approved,
        status4k: RequestStatus.declined,
      );
    await app.search(tester);

    expect(find.text('Alien'), findsOneWidget);
    expect(find.text('Processing'), findsOneWidget);
    expect(find.text('Request approved'), findsOneWidget);
    expect(find.text('4K: Not available'), findsOneWidget);
    expect(find.text('4K: Request declined'), findsOneWidget);
    // Asked for already in the one variant, declined in the other.
    expect(_request, findsNothing);
    expect(_request4k, findsOneWidget);
    expect(app.wishes.reads, [
      const DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: 1),
    ]);

    // The result itself still leads to adding it.
    await tester.tap(find.text('Alien'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Add'), findsOneWidget);
    await app.back(tester);

    await tester.tap(_details);
    await tester.pumpAndSettle();
    expect(find.text('Wishes item 1 detail'), findsOneWidget);
    await app.back(tester);

    await tester.tap(_request4k);
    await tester.pumpAndSettle();
    expect(find.text('Wishes item 1 request4k'), findsOneWidget);
    app.wishes.own = _title(
      mediaId: 10,
      availability: Availability.processing,
      status: RequestStatus.approved,
      status4k: RequestStatus.pending,
    );
    await app.back(tester);

    // Read again on the way back.
    expect(find.text('4K: Request waiting for approval'), findsOneWidget);
    expect(find.text('4K: Request declined'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('a title the server has no record of is offered at once', (
    tester,
  ) async {
    final app = await _App.start(tester);
    await app.search(tester);

    expect(app.wishes.reads, isEmpty);
    expect(find.text('Not available'), findsOneWidget);
    expect(_request4k, findsOneWidget);
    // The result itself leads to the service's screen of the title.
    expect(_details, findsNothing);

    await tester.tap(_request);
    await tester.pumpAndSettle();
    expect(find.text('Wishes item 1 request'), findsOneWidget);
    app.wishes.own = _title(
      mediaId: 10,
      availability: Availability.pending,
      status: RequestStatus.pending,
    );
    await app.back(tester);

    expect(find.text('Waiting for approval'), findsOneWidget);
    expect(find.text('Request waiting for approval'), findsOneWidget);
    expect(_request, findsNothing);
    await app.stop(tester);
  });

  testWidgets('back from the screen of a title it is read again', (
    tester,
  ) async {
    final app = await _App.start(tester);
    await app.search(tester);

    await tester.tap(find.text('Alien'));
    await tester.pumpAndSettle();
    expect(find.text('Wishes item 1 detail'), findsOneWidget);
    app.wishes.own = _title(mediaId: 10, status: RequestStatus.failed);
    await app.back(tester);

    expect(find.text('Request failed'), findsOneWidget);
    expect(_request, findsNothing);
    await app.stop(tester);
  });

  for (final (permissions, standard, in4k) in [
    (<ServicePermission>{}, false, false),
    ({ServicePermission.requestMovies}, true, false),
    ({ServicePermission.request4kMovies}, false, true),
    // Those for series say nothing about a movie.
    (
      {ServicePermission.requestSeries, ServicePermission.request4kSeries},
      false,
      false,
    ),
  ]) {
    testWidgets('$permissions decides what a movie offers', (tester) async {
      final app = await _App.start(tester, permissions: permissions);
      await app.search(tester);

      expect(find.text('Not available'), findsOneWidget);
      expect(_request, standard ? findsOneWidget : findsNothing);
      expect(_request4k, in4k ? findsOneWidget : findsNothing);
      // Nothing is said of a 4K variant that neither exists nor is on offer.
      expect(
        find.text('4K: Not available'),
        in4k ? findsOneWidget : findsNothing,
      );
      await app.stop(tester);
    });
  }

  testWidgets('without a request capability only the status shows', (
    tester,
  ) async {
    final app = await _App.start(tester, requests: false, library: true);
    await app.search(tester);

    expect(find.text('Not available'), findsOneWidget);
    expect(_request, findsNothing);
    expect(_request4k, findsNothing);
    expect(_details, findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('blocklisted offers nothing; a series can gain seasons', (
    tester,
  ) async {
    final app = await _App.start(tester);
    app.wishes.found = _title(
      availability: Availability.blocklisted,
      availability4k: Availability.blocklisted,
    );
    await app.search(tester);
    expect(find.text('Blocklisted'), findsOneWidget);
    expect(_request, findsNothing);
    expect(_request4k, findsNothing);

    app.wishes
      ..found = _title(
        type: DiscoveryMediaType.series,
        mediaId: 10,
        availability: Availability.available,
      )
      ..own = _title(
        type: DiscoveryMediaType.series,
        mediaId: 10,
        availability: Availability.available,
        status: RequestStatus.completed,
      );
    await app.search(tester, 'alien earth');
    await tester.tap(find.widgetWithText(Tab, 'Series (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Available'), findsOneWidget);
    expect(find.text('Request completed'), findsOneWidget);
    expect(_request, findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('nothing is offered until the requests of a title are read', (
    tester,
  ) async {
    final app = await _App.start(tester);
    final gate = Completer<void>();
    app.wishes
      ..found = _title(mediaId: 10)
      ..own = _title(mediaId: 10)
      ..gate = gate
      ..failure = const Unreachable();
    await typeAndWait(tester, 'alien');
    await step(tester);

    expect(find.text('Not available'), findsOneWidget);
    expect(_reading, findsOneWidget);
    expect(_request, findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('The request status could not be read.'), findsOneWidget);
    expect(_request, findsNothing);

    app.wishes.failure = null;
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await tester.pumpAndSettle();

    expect(find.text('The request status could not be read.'), findsNothing);
    expect(_enabled(tester, _request), isTrue);
    expect(app.wishes.reads, hasLength(2));
    await app.stop(tester);
  });

  testWidgets('what may be out of date cannot be pressed', (tester) async {
    final app = await _App.start(tester);
    app.wishes
      ..found = _title(mediaId: 10)
      ..own = _title(mediaId: 10);
    await app.search(tester);
    await tester.tap(_request);
    await tester.pumpAndSettle();
    final gate = Completer<void>();
    app.wishes
      ..gate = gate
      ..failure = const Unreachable();
    // The progress bar does not settle while the read waits.
    app.app.services.navigator.router!.pop();
    await step(tester);
    await step(tester);

    expect(_reading, findsOneWidget);
    expect(_enabled(tester, _request), isFalse);
    gate.complete();
    await tester.pumpAndSettle();

    expect(_enabled(tester, _request), isFalse);
    expect(find.text('The request status could not be read.'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('an older read answering late is dropped', (tester) async {
    final app = await _App.start(tester);
    final older = Completer<void>();
    app.wishes
      ..found = _title(mediaId: 10)
      ..own = _title(mediaId: 10)
      ..gate = older;
    await typeAndWait(tester, 'alien');
    await step(tester);

    // The way to the title's screen and back reads again while the first read
    // still waits.
    await tester.tap(find.text('Alien'));
    await step(tester);
    await step(tester);
    app.wishes
      ..gate = null
      ..own = _title(mediaId: 10, status: RequestStatus.pending);
    await app.back(tester);
    expect(app.wishes.reads, hasLength(2));
    expect(find.text('Request waiting for approval'), findsOneWidget);

    older.complete();
    await tester.pumpAndSettle();

    expect(find.text('Request waiting for approval'), findsOneWidget);
    expect(_request, findsNothing);
    await app.stop(tester);
  });

  testWidgets('what was read stays while no row shows it', (tester) async {
    final app = await _App.start(tester);
    app.wishes
      ..found = _title(mediaId: 10)
      ..own = _title(mediaId: 10, status: RequestStatus.declined);
    await app.search(tester);
    expect(app.wishes.reads, hasLength(1));

    await tester.tap(find.widgetWithText(Tab, 'Series (0)'));
    await tester.pumpAndSettle();
    expect(find.text('Alien'), findsNothing);
    await tester.tap(find.widgetWithText(Tab, 'Movies (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Request declined'), findsOneWidget);
    expect(app.wishes.reads, hasLength(1));
    await app.stop(tester);
  });

  testWidgets('a request still on its way when back is read once answered', (
    tester,
  ) async {
    final app = await _App.start(tester);
    await app.search(tester);
    await tester.tap(_request);
    await tester.pumpAndSettle();
    const ref = DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: 1);
    app.wishes.sends.add((title: ref, is4k: false, sending: true));

    // The server does not know of it yet. The progress bar does not settle.
    app.app.services.navigator.router!.pop();
    await step(tester);
    await step(tester);
    expect(_sending, findsOneWidget);
    expect(_enabled(tester, _request), isFalse);
    expect(_enabled(tester, _request4k), isFalse);

    app.wishes.own = _title(mediaId: 10, status: RequestStatus.pending);
    app.wishes.sends.add((title: ref, is4k: false, sending: false));
    await tester.pumpAndSettle();

    expect(_sending, findsNothing);
    expect(find.text('Request waiting for approval'), findsOneWidget);
    expect(_request, findsNothing);
    expect(_enabled(tester, _request4k), isTrue);
    await app.stop(tester);
  });

  testWidgets('a result stays in place when a request service answers late', (
    tester,
  ) async {
    final app = await _App.start(tester, library: true);
    final gate = Completer<void>();
    app.wishes.searchGate = gate;
    await typeAndWait(tester, 'alien');
    app.films['Films']!.answer([
      AddCandidate(
        kind: MediaKind.movie,
        title: 'Alien',
        externalIds: const ExternalIds(tmdbId: 1),
        sourceByInstance: {
          app.filmsId!: {'tmdbId': 1},
        },
      ),
    ]);
    await step(tester);
    expect(_request, findsNothing);
    final poster = tester.element(find.byType(SearchPoster));
    final name = tester.element(find.text('Alien'));

    gate.complete();
    await tester.pumpAndSettle();

    expect(_request, findsOneWidget);
    expect(tester.element(find.byType(SearchPoster)), same(poster));
    expect(tester.element(find.text('Alien')), same(name));
    await app.stop(tester);
  });

  testWidgets('another search reads the requests anew', (tester) async {
    final app = await _App.start(tester);
    app.wishes
      ..found = _title(mediaId: 10)
      ..own = _title(mediaId: 10, status: RequestStatus.declined);
    await app.search(tester);
    expect(find.text('Request declined'), findsOneWidget);

    app.wishes.own = _title(mediaId: 10, status: RequestStatus.pending);
    await app.search(tester, 'aliens');

    expect(find.text('Request waiting for approval'), findsOneWidget);
    expect(app.wishes.reads, hasLength(2));
    await app.stop(tester);
  });

  testWidgets('several request services are told apart', (tester) async {
    final app = await _App.start(tester, names: ['Wishes', 'More wishes']);
    await app.search(tester);

    expect(find.text('Alien'), findsOneWidget);
    expect(find.text('Wishes'), findsOneWidget);
    expect(find.text('More wishes'), findsOneWidget);
    expect(_request, findsNWidgets(2));
    // The result leads to the first; the second has a button of its own.
    expect(_details, findsNothing);

    await tester.tap(_request.last);
    await tester.pumpAndSettle();
    expect(find.text('More wishes item 1 request'), findsOneWidget);
    await app.back(tester);
    expect(app.servers['More wishes']!.reads, hasLength(1));
    expect(app.wishes.reads, isEmpty);

    await tester.tap(find.widgetWithText(TextButton, 'Details in More wishes'));
    await tester.pumpAndSettle();
    expect(find.text('More wishes item 1 detail'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('large text fits a small phone, with targets and labels', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = tester.ensureSemantics();
    final app = await _App.start(
      tester,
      library: true,
      size: const Size(320, 900),
    );
    await app.search(tester);

    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    // The buttons are targets of their own, not part of the result's.
    expect(find.bySemanticsLabel('Request'), findsOneWidget);
    expect(find.bySemanticsLabel('Request in 4K'), findsOneWidget);
    semantics.dispose();
    await app.stop(tester);
  });
}

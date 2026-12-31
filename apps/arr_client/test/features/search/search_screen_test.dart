library;

import 'dart:async';

import 'package:arr_client/features/search/add_request.dart';
import 'package:arr_client/features/search/search_facts.dart';
import 'package:arr_client/features/search/search_notifier.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:drift/drift.dart' show QueryExecutor;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../../app/navigation_test.dart' show usePhone;
import '../../app/support.dart';
import '../../text_fits.dart';

class Question {
  Question(this.term);

  final String term;
  final _answer = Completer<Result<Object, ServiceFailure>>();
}

class Server {
  final asked = <Question>[];

  final shelves = <DiscoveryCategory>[];

  var trending = <DiscoveryTitle>[];

  var searchesPeople = false;

  var people = <PersonHit>[];

  ServiceFailure? trendingFailure;

  List<String> get terms => [for (final question in asked) question.term];

  void answer(List<AddCandidate> found) =>
      asked.last._answer.complete(Ok(found));

  void answerTitles(List<DiscoveryTitle> found) => asked.last._answer.complete(
    Ok(ResultPage(items: found, page: 1, hasMore: false)),
  );

  void answerPartly(
    List<AddCandidate> found,
    Set<MediaKind> failed, [
    ServiceFailure failure = const ServerError(),
  ]) => asked.last._answer.complete(
    Ok(LookupFound(found, failure: failure, failedKinds: failed)),
  );

  void fail([ServiceFailure failure = const Unreachable()]) =>
      asked.last._answer.complete(Err(failure));
}

class _Lookup implements PartialLookup {
  _Lookup(this.server, this.itemKinds);

  final Server server;

  @override
  final Set<MediaKind> itemKinds;

  @override
  ServiceResult<List<AddCandidate>> lookup(String term) async =>
      switch (await lookupFound(term)) {
        Ok(:final value) => Ok(value.candidates),
        Err(:final error) => Err(error),
      };

  @override
  ServiceResult<LookupFound> lookupFound(String term) async {
    final question = Question(term);
    server.asked.add(question);
    return switch (await question._answer.future) {
      Ok(:final value) when value is LookupFound => Ok(value),
      Ok(:final value) => Ok(LookupFound(value as List<AddCandidate>)),
      Err(:final error) => Err(error),
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ExplainedLookup extends _Lookup implements ExplainedLookup {
  _ExplainedLookup(super.server, super.itemKinds);

  @override
  LocalizedText get emptyAnswerNote =>
      (_) => 'It may be the metadata.';

  @override
  Uri get helpPage => Uri.https('docs.test', '/books');
}

class _Browser extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final opened = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    return true;
  }
}

class _Discovery implements DiscoveryProvider {
  _Discovery(this.server, this.instanceId);

  final Server server;
  final String instanceId;

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> search(
    String term, {
    int page = 1,
  }) async {
    final question = Question(term);
    server.asked.add(question);
    return switch (await question._answer.future) {
      Ok(:final value) => Ok(value as ResultPage<DiscoveryTitle>),
      Err(:final error) => Err(error),
    };
  }

  @override
  ServiceResult<ResultPage<DiscoveryTitle>> discover(
    DiscoveryCategory category, {
    int page = 1,
  }) async {
    server.shelves.add(category);
    final failure = server.trendingFailure;
    if (failure != null) return Err(failure);
    return Ok(ResultPage(items: server.trending, page: 1, hasMore: false));
  }

  @override
  ModuleRoute detailRoute(DiscoveryTitle title) => ModuleRoute(
    instanceId: instanceId,
    path: 'requests/items/${title.tmdbId}',
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PeopleDiscovery extends _Discovery implements PeopleSearch {
  _PeopleDiscovery(super.server, super.instanceId);

  @override
  ServiceResult<DiscoverySearch> searchWithPeople(
    String term, {
    int page = 1,
  }) async => switch (await search(term, page: page)) {
    Ok(:final value) => Ok(
      DiscoverySearch(titles: value, people: server.people),
    ),
    Err(:final error) => Err(error),
  };
}

class SearchModule extends FakeModule {
  SearchModule(
    super.id,
    this.servers, {
    super.itemKind,
    this.itemKinds,
    this.explained = false,
    bool discovery = false,
    this.libraries = const {},
    super.category,
  }) : super(
         offers: {
           discovery ? CapabilityKind.discovery : CapabilityKind.lookup,
           if (libraries.isNotEmpty) CapabilityKind.library,
         },
       );

  final Map<String, Server> servers;

  final Map<String, LibraryProvider> libraries;

  final Set<MediaKind>? itemKinds;

  final bool explained;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final server = servers.putIfAbsent(context.instance.name, Server.new);
    final Capability? found = switch (T) {
      const (LookupProvider) =>
        explained
            ? _ExplainedLookup(server, itemKinds ?? {itemKind})
            : _Lookup(server, itemKinds ?? {itemKind}),
      const (DiscoveryProvider) =>
        server.searchesPeople
            ? _PeopleDiscovery(server, context.instance.id)
            : _Discovery(server, context.instance.id),
      const (LibraryProvider) => libraries[context.instance.name],
      _ => null,
    };
    return found as T?;
  }
}

const _musicAndBooks = [
  MediaKind.artist,
  MediaKind.album,
  MediaKind.author,
  MediaKind.book,
];

class Search {
  Search._(this.app, this.servers, this.modules);

  final TestApp app;
  final Map<String, Server> servers;
  final Map<String, SearchModule> modules;

  final ids = <String, String>{};

  static Future<Search> start(
    WidgetTester tester, {
    Map<String, String> instances = const {
      'Films': 'movies',
      'Films 4K': 'movies',
      'Shows': 'shows',
    },
    Size size = const Size(400, 800),
    Map<String, LibraryProvider> movieLibraries = const {},
    Map<String, LibraryProvider> showLibraries = const {},
    Map<String, LibraryProvider> musicLibraries = const {},
    Map<String, Server> served = const {},
    List<String> recents = const [],
    bool artwork = true,
    LibraryLayout? layout,
    String? sort,
    QueryExecutor? database,
  }) async {
    usePhone(tester, size);
    final servers = <String, Server>{...served};
    final modules = {
      'movies': SearchModule('movies', servers, libraries: movieLibraries),
      'shows': SearchModule(
        'shows',
        servers,
        itemKind: MediaKind.series,
        libraries: showLibraries,
      ),
      'requests': SearchModule('requests', servers, discovery: true),
      for (final kind in _musicAndBooks)
        kind.name: SearchModule(kind.name, servers, itemKind: kind),
      'music': SearchModule(
        'music',
        servers,
        itemKind: MediaKind.artist,
        itemKinds: {MediaKind.artist, MediaKind.album},
        category: ModuleCategory.music,
        libraries: musicLibraries,
      ),
      'library': SearchModule(
        'library',
        servers,
        itemKind: MediaKind.author,
        itemKinds: {MediaKind.author, MediaKind.book},
        explained: true,
      ),
    };
    final app = await TestApp.start(
      tester,
      modules: modules.values,
      database: database,
    );
    final search = Search._(app, servers, modules);
    for (final MapEntry(key: name, value: module) in instances.entries) {
      search.ids[name] = await app.add(modules[module]!, name);
    }
    if (!artwork) {
      await app.services.preferences.setLoadThirdPartyArtwork(false);
    }
    if (layout != null) {
      await app.services.preferences.saveSearchLayout(
        await app.activeProfile,
        layout,
      );
    }
    if (sort != null) {
      await app.services.preferences.saveSearchSort(
        await app.activeProfile,
        sort,
      );
    }
    if (recents.isNotEmpty) {
      await app.services.preferences.saveRecentSearches(
        await app.activeProfile,
        recents,
      );
    }
    await app.pump(tester);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    return search;
  }

  Server operator [](String name) => servers[name]!;

  ItemRef held(String instance, [MediaKind kind = MediaKind.movie]) =>
      ItemRef(instanceId: ids[instance]!, kind: kind, remoteId: 5);

  AddCandidate movie(
    String instance,
    String title,
    int tmdb, {
    bool inLibrary = false,
    List<MediaImage> images = const [],
    CandidateFacts facts = const CandidateFacts(),
  }) => AddCandidate(
    kind: MediaKind.movie,
    title: title,
    year: 1979,
    facts: facts,
    overview: 'The crew of a ship answers a signal.',
    externalIds: ExternalIds(tmdbId: tmdb),
    images: images,
    existingRefs: [if (inLibrary) held(instance)],
    sourceByInstance: {
      ids[instance]!: {'tmdbId': tmdb},
    },
  );

  AddCandidate series(
    String instance,
    String title,
    int tvdb, {
    CandidateFacts facts = const CandidateFacts(),
  }) => AddCandidate(
    kind: MediaKind.series,
    title: title,
    year: 2006,
    overview: 'A look at the planet.',
    facts: facts,
    externalIds: ExternalIds(tvdbId: tvdb),
    sourceByInstance: {
      ids[instance]!: {'tvdbId': tvdb},
    },
  );

  Future<void> stop(WidgetTester tester) => app.stop(tester);
}

Future<void> step(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> typeAndWait(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump(searchDebounce);
  await step(tester);
}

Finder tab(String text) => find.widgetWithText(Tab, text);

DiscoveryTitle title(String name, int tmdb) => DiscoveryTitle(
  tmdbId: tmdb,
  mediaType: DiscoveryMediaType.movie,
  title: name,
  availability: Availability.unknown,
  availability4k: Availability.unknown,
);

void main() {
  testWidgets('typing is searched once it pauses', (tester) async {
    final search = await Search.start(tester);
    expect(find.textContaining('Type a name'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'al');
    await tester.pump(searchDebounce ~/ 2);
    await tester.enterText(find.byType(TextField), 'alien');
    await tester.pump(searchDebounce ~/ 2);
    expect(search['Films'].asked, isEmpty);
    await tester.pump(searchDebounce ~/ 2);

    for (final server in ['Films', 'Films 4K', 'Shows']) {
      expect(search[server].terms, ['alien'], reason: server);
    }
    await search.stop(tester);
  });

  testWidgets('one character is searched only when submitted', (tester) async {
    final search = await Search.start(tester);

    await typeAndWait(tester, 'm');
    expect(search['Films'].asked, isEmpty);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await step(tester);

    expect(search['Films'].terms, ['m']);
    await search.stop(tester);
  });

  testWidgets('results are grouped by type, merged and marked', (tester) async {
    final search = await Search.start(tester);
    await typeAndWait(tester, 'alien');

    search['Films'].answer([
      search.movie('Films', 'Alien', 1, inLibrary: true),
    ]);
    search['Films 4K'].answer([
      search.movie('Films 4K', 'Alien', 1, inLibrary: true),
      search.movie('Films 4K', 'Aliens', 2),
    ]);
    search['Shows'].answer([search.series('Shows', 'Alien: Earth', 7)]);
    await tester.pumpAndSettle();

    expect(tab('Movies (2)'), findsOneWidget);
    expect(tab('Series (1)'), findsOneWidget);
    expect(find.text('Alien'), findsOneWidget);
    expect(find.text('In Films'), findsOneWidget);
    expect(find.text('In Films 4K'), findsOneWidget);
    expect(find.text('Aliens'), findsOneWidget);
    expect(find.textContaining('In Films'), findsNWidgets(2));
    expect(find.text('1979'), findsNWidgets(2));
    expect(find.text('Alien: Earth'), findsNothing);
    expect(find.bySemanticsLabel('3 results'), findsOneWidget);

    await tester.tap(tab('Series (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Alien: Earth'), findsOneWidget);
    await search.stop(tester);
  });

  testWidgets('music and books have a group for each kind', (tester) async {
    final search = await Search.start(
      tester,
      instances: {for (final kind in _musicAndBooks) kind.name: kind.name},
      size: const Size(600, 800),
      layout: LibraryLayout.list,
    );
    await typeAndWait(tester, 'blue');
    for (final kind in _musicAndBooks) {
      search[kind.name].answer([
        AddCandidate(
          kind: kind,
          title: 'Blue ${kind.name}',
          parentTitle: kind == MediaKind.album ? 'The Band' : null,
          externalIds: const ExternalIds(foreignId: '1', musicBrainzId: '1'),
          sourceByInstance: {search.ids[kind.name]!: const {}},
        ),
      ]);
    }
    await tester.pumpAndSettle();

    for (final (label, kind) in [
      ('Artists (1)', MediaKind.artist),
      ('Albums (1)', MediaKind.album),
      ('Authors (1)', MediaKind.author),
      ('Books (1)', MediaKind.book),
    ]) {
      await tester.ensureVisible(tab(label));
      await tester.tap(tab(label));
      await tester.pumpAndSettle();
      expect(find.text('Blue ${kind.name}'), findsOneWidget, reason: label);
      expect(
        find.text('The Band'),
        kind == MediaKind.album ? findsOneWidget : findsNothing,
      );
    }
    await search.stop(tester);
  });

  testWidgets('results appear as they arrive and stay where they are', (
    tester,
  ) async {
    final search = await Search.start(tester);
    await typeAndWait(tester, 'alien');

    search['Films 4K'].answer([search.movie('Films 4K', 'Aliens', 2)]);
    await step(tester);
    expect(find.text('Aliens'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    final first = tester.getTopLeft(find.text('Aliens'));

    search['Films'].answer([
      search.movie('Films', 'Alien', 1),
      search.movie('Films', 'Aliens', 2, inLibrary: true),
    ]);
    search['Shows'].answer([]);
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(find.text('Aliens')), first);
    expect(tester.getTopLeft(find.text('Alien')).dy, greaterThan(first.dy));
    expect(find.text('In Films'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await search.stop(tester);
  });

  testWidgets('a mark that arrives later does not move the next row', (
    tester,
  ) async {
    final search = await Search.start(tester);
    await typeAndWait(tester, 'alien');
    search['Films'].answer([
      search.movie('Films', 'Alien', 1),
      search.movie('Films', 'Aliens', 2),
    ]);
    await step(tester);
    final second = tester.getTopLeft(find.text('Aliens'));

    search['Films 4K'].answer([
      search.movie('Films 4K', 'Alien', 1, inLibrary: true),
    ]);
    await step(tester);

    expect(find.text('In Films 4K'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Aliens')), second);
    await search.stop(tester);
  });

  testWidgets('what a replaced search answers late is dropped', (tester) async {
    final search = await Search.start(tester, instances: {'Films': 'movies'});
    await typeAndWait(tester, 'alien');
    await typeAndWait(tester, 'heat');
    final server = search['Films'];
    expect(server.terms, ['alien', 'heat']);

    server.answer([search.movie('Films', 'Heat', 2)]);
    await tester.pumpAndSettle();
    server.asked.first._answer.complete(
      Ok([search.movie('Films', 'Alien', 1)]),
    );
    await tester.pumpAndSettle();

    expect(find.text('Heat'), findsOneWidget);
    expect(find.text('Alien'), findsNothing);
    await search.stop(tester);
  });

  testWidgets('clearing the field drops the results and what is under way', (
    tester,
  ) async {
    final search = await Search.start(tester, instances: {'Films': 'movies'});
    await typeAndWait(tester, 'alien');

    await tester.tap(find.byTooltip('Clear search'));
    await step(tester);
    search['Films'].answer([search.movie('Films', 'Alien', 1)]);
    await tester.pumpAndSettle();

    expect(find.textContaining('Type a name'), findsOneWidget);
    expect(find.text('Alien'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await search.stop(tester);
  });

  testWidgets('a failed service is named beside what the others gave', (
    tester,
  ) async {
    final search = await Search.start(tester);
    await typeAndWait(tester, 'alien');
    search['Films'].answer([search.movie('Films', 'Alien', 1)]);
    search['Films 4K'].fail();
    search['Shows'].fail(const ServerError());
    await tester.pumpAndSettle();

    expect(find.text('Alien'), findsOneWidget);
    expect(find.text('Films 4K could not be searched'), findsOneWidget);
    expect(find.text('Shows could not be searched'), findsOneWidget);
    await tester.tap(tab('Series (0)'));
    await tester.pumpAndSettle();
    expect(
      find.text('The services that answered found nothing for "alien".'),
      findsOneWidget,
    );
    await tester.tap(tab('Movies (1)'));
    await tester.pumpAndSettle();
    final place = tester.getTopLeft(find.text('Alien'));

    await tester.tap(find.byTooltip('Retry'));
    await step(tester);

    expect(search['Films'].asked, hasLength(1));
    expect(search['Films 4K'].terms, ['alien', 'alien']);
    expect(search['Shows'].terms, ['alien', 'alien']);
    expect(find.textContaining('could not be searched'), findsNothing);
    expect(tester.getTopLeft(find.text('Alien')), place);

    search['Films 4K'].answer([
      search.movie('Films 4K', 'Alien', 1, inLibrary: true),
    ]);
    search['Shows'].fail();
    await tester.pumpAndSettle();

    expect(find.text('In Films 4K'), findsOneWidget);
    expect(find.text('Films 4K could not be searched'), findsNothing);
    expect(find.text('Shows could not be searched'), findsOneWidget);
    await search.stop(tester);
  });

  testWidgets('a service whose album search failed still gives its artists', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = tester.ensureSemantics();
    final search = await Search.start(
      tester,
      instances: {'Music': 'music'},
      size: const Size(320, 640),
    );
    await typeAndWait(tester, 'bonobo');
    search['Music'].answerPartly(
      [
        AddCandidate(
          kind: MediaKind.artist,
          title: 'Bonobo',
          externalIds: const ExternalIds(musicBrainzId: '1'),
          sourceByInstance: {search.ids['Music']!: const {}},
        ),
      ],
      {MediaKind.album},
    );
    await tester.pumpAndSettle();

    expect(find.text('Bonobo'), findsOneWidget);
    expect(find.text('Albums of Music could not be searched'), findsOneWidget);
    expect(find.text('Music could not be searched'), findsNothing);
    expect(find.byTooltip('Retry'), findsOneWidget);
    await expectAccessibleThroughout(tester);
    await tester.tap(find.byTooltip('Retry'));
    await step(tester);
    expect(search['Music'].terms, ['bonobo', 'bonobo']);
    search['Music'].answer(const []);
    await tester.pumpAndSettle();
    expect(find.textContaining('could not be searched'), findsNothing);
    expect(find.text('Bonobo'), findsOneWidget);
    semantics.dispose();
    await search.stop(tester);
  });

  testWidgets('nothing found says so', (tester) async {
    final search = await Search.start(tester, instances: {'Films': 'movies'});
    await typeAndWait(tester, 'zzz');
    search['Films'].answer([]);
    await tester.pumpAndSettle();

    expect(find.text('Nothing found for "zzz".'), findsOneWidget);
    expect(find.byType(TabBar), findsNothing);
    await search.stop(tester);
  });

  testWidgets('a series says its network, seasons, genres, status and rating', (
    tester,
  ) async {
    final search = await Search.start(tester, instances: {'Shows': 'shows'});
    await typeAndWait(tester, 'planet');
    search['Shows'].answer([
      search.series(
        'Shows',
        'Planet Earth',
        1,
        facts: const CandidateFacts(
          network: 'BBC One',
          seasonCount: 2,
          genres: ['Documentary', 'Nature'],
          status: SeriesStatus.ended,
          rating: 9.4,
        ),
      ),
      search.series(
        'Shows',
        'Planet Earth III',
        2,
        facts: const CandidateFacts(
          seasonCount: 1,
          status: SeriesStatus.upcoming,
        ),
      ),
      search.series(
        'Shows',
        'Planet Earth Live',
        3,
        facts: const CandidateFacts(status: SeriesStatus.continuing),
      ),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('2006, BBC One'), findsOneWidget);
    expect(find.text('2 seasons, Documentary, Nature'), findsOneWidget);
    expect(find.text('Ended'), findsOneWidget);
    expect(find.text('Rating 9.4'), findsOneWidget);
    expect(find.text('1 season'), findsOneWidget);
    expect(find.text('Continuing'), findsNothing);
    expect(find.text('Upcoming'), findsOneWidget);
    expect(find.text('Ended'), findsOneWidget);
    expect(find.textContaining('Rating'), findsOneWidget);
    final semantics = tester.ensureSemantics();
    expect(
      find.bySemanticsLabel(
        RegExp(
          'Planet Earth.*BBC One.*2 seasons.*Ended.*Rating 9.4',
          dotAll: true,
        ),
      ),
      findsOneWidget,
    );
    semantics.dispose();
    await search.stop(tester);
  });

  testWidgets('a movie says its runtime, studio, certification, genres, '
      'status and rating', (tester) async {
    final search = await Search.start(tester, instances: {'Films': 'movies'});
    await typeAndWait(tester, 'alien');
    search['Films'].answer([
      search.movie(
        'Films',
        'Alien',
        1,
        inLibrary: true,
        facts: const CandidateFacts(
          runtimeMinutes: 117,
          studio: 'Brandywine',
          certification: 'R',
          genres: ['Horror', 'Science Fiction'],
          movieStatus: MovieStatus.released,
          rating: 8.1,
          ratingSource: 'IMDb',
        ),
      ),
      search.movie(
        'Films',
        'Alien Next',
        2,
        facts: const CandidateFacts(
          runtimeMinutes: 61,
          movieStatus: MovieStatus.inCinemas,
        ),
      ),
      search.movie(
        'Films',
        'Alien Later',
        3,
        facts: const CandidateFacts(movieStatus: MovieStatus.announced),
      ),
      search.movie(
        'Films',
        'Alien Maybe',
        4,
        facts: const CandidateFacts(movieStatus: MovieStatus.tba),
      ),
      search.movie(
        'Films',
        'Alien Gone',
        5,
        facts: const CandidateFacts(
          movieStatus: MovieStatus.deleted,
          runtimeMinutes: 90,
        ),
      ),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('1979, Brandywine'), findsOneWidget);
    expect(find.text('1 h 57 min, R, Horror, Science Fiction'), findsOneWidget);
    expect(find.text('Released'), findsOneWidget);
    expect(find.text('IMDb 8.1'), findsOneWidget);
    expect(find.text('In Films'), findsOneWidget);
    expect(find.text('1 h 1 min'), findsOneWidget);
    expect(find.text('In cinemas'), findsOneWidget);
    expect(find.text('Announced'), findsOneWidget);
    final colors = ItemStateColors.ofContext(
      tester.element(find.text('Alien Next')),
    );
    Color? chipColor(String word) => tester
        .widgetList<DecoratedBox>(
          find.ancestor(
            of: find.text(word),
            matching: find.byType(DecoratedBox),
          ),
        )
        .map((box) => (box.decoration as BoxDecoration).color)
        .firstWhere((color) => color != null, orElse: () => null);
    expect(chipColor('In cinemas'), colors.onAir.container);
    expect(chipColor('Announced'), colors.unreleased.container);
    expect(chipColor('Released'), colors.unmonitored.container);
    expect(chipColor('To be announced'), colors.unreleased.container);
    final tba = find.ancestor(
      of: find.text('To be announced'),
      matching: find.byType(StateChip),
    );
    expect(
      find.descendant(of: tba, matching: find.byIcon(Icons.hourglass_empty)),
      findsOneWidget,
    );
    expect(find.text('Deleted'), findsNothing);
    final gone = find.ancestor(
      of: find.text('1 h 30 min'),
      matching: find.byType(Column),
    );
    expect(
      find.descendant(of: gone.first, matching: find.byType(StateChip)),
      findsNothing,
    );
    final semantics = tester.ensureSemantics();
    expect(
      find.bySemanticsLabel(
        RegExp(
          'Alien.*Brandywine.*1 h 57 min.*Released.*IMDb 8.1.*In Films',
          dotAll: true,
        ),
      ),
      findsOneWidget,
    );
    semantics.dispose();
    await search.stop(tester);
  });

  testWidgets('a movie with the facts fits a small phone at large text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = tester.ensureSemantics();
    final search = await Search.start(
      tester,
      instances: {'Films': 'movies'},
      size: const Size(320, 640),
    );
    await typeAndWait(tester, 'alien');
    search['Films'].answer([
      search.movie(
        'Films',
        'A title long enough to need more than one line of a small phone',
        1,
        inLibrary: true,
        facts: const CandidateFacts(
          runtimeMinutes: 117,
          studio: 'A studio with a long name',
          certification: 'NC-17',
          genres: ['Horror', 'Science Fiction', 'Thriller'],
          movieStatus: MovieStatus.inCinemas,
          rating: 8.1,
          ratingSource: 'Metacritic',
        ),
      ),
    ]);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await expectAccessibleThroughout(tester);
    semantics.dispose();
    await search.stop(tester);
  });

  testWidgets('an artist and an album say what tells them apart', (
    tester,
  ) async {
    final search = await Search.start(tester, instances: {'Music': 'music'});
    await typeAndWait(tester, 'nirvana');
    search['Music'].answer([
      AddCandidate(
        kind: MediaKind.artist,
        title: 'Nirvana',
        externalIds: const ExternalIds(musicBrainzId: 'a'),
        sourceByInstance: {search.ids['Music']!: const {}},
        facts: const CandidateFacts(
          typeLabel: 'Group',
          disambiguation: 'US grunge band',
          genres: ['Grunge'],
          status: SeriesStatus.ended,
          rating: 9.1,
          showsContinuing: true,
        ),
      ),
      AddCandidate(
        kind: MediaKind.artist,
        title: 'Nirvana',
        externalIds: const ExternalIds(musicBrainzId: 'b'),
        sourceByInstance: {search.ids['Music']!: const {}},
        facts: const CandidateFacts(
          typeLabel: 'Group',
          disambiguation: '60s UK band',
          status: SeriesStatus.continuing,
          showsContinuing: true,
        ),
      ),
      AddCandidate(
        kind: MediaKind.album,
        title: 'Nevermind',
        parentTitle: 'Nirvana',
        year: 1991,
        externalIds: const ExternalIds(musicBrainzId: 'c'),
        sourceByInstance: {search.ids['Music']!: const {}},
        facts: const CandidateFacts(
          typeLabel: 'Album, Compilation',
          trackCount: 13,
          genres: ['Grunge'],
          rating: 8,
        ),
      ),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('Group, US grunge band, Grunge'), findsOneWidget);
    expect(find.text('Group, 60s UK band'), findsOneWidget);
    expect(find.text('Ended'), findsOneWidget);
    expect(find.text('Continuing'), findsOneWidget);
    expect(find.text('Rating 9.1'), findsOneWidget);
    await tester.tap(tab('Albums (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Nirvana, 1991'), findsOneWidget);
    expect(find.text('Album, Compilation, 13 tracks, Grunge'), findsOneWidget);
    expect(find.text('Rating 8.0'), findsOneWidget);
    await search.stop(tester);
  });

  testWidgets('the facts are one spoken sentence and nothing else', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FactLines(
            facts: CandidateFacts(
              typeLabel: 'Group',
              disambiguation: 'US grunge band',
              genres: ['Grunge'],
              status: SeriesStatus.continuing,
              showsContinuing: true,
              rating: 9.1,
            ),
          ),
        ),
      ),
    );

    final node = tester.getSemantics(find.byType(FactLines));
    expect(node.label, 'Group, US grunge band, Grunge. Continuing. Rating 9.1');
    final spoken = <String>[];
    void collect(SemanticsNode node) {
      if (node.label.isNotEmpty) spoken.add(node.label);
      node.visitChildren((child) {
        collect(child);
        return true;
      });
    }

    collect(node);
    expect(spoken, ['Group, US grunge band, Grunge. Continuing. Rating 9.1']);
    semantics.dispose();
  });

  testWidgets('the facts of an artist fit a small phone at large text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = tester.ensureSemantics();
    final search = await Search.start(
      tester,
      instances: {'Music': 'music'},
      size: const Size(320, 640),
    );
    await typeAndWait(tester, 'nirvana');
    search['Music'].answer([
      AddCandidate(
        kind: MediaKind.artist,
        title: 'An artist with a name that needs more than one line',
        externalIds: const ExternalIds(musicBrainzId: 'a'),
        sourceByInstance: {search.ids['Music']!: const {}},
        facts: const CandidateFacts(
          typeLabel: 'Orchestra',
          disambiguation: 'A long note that tells two artists apart',
          genres: ['Progressive rock', 'Experimental'],
          status: SeriesStatus.continuing,
          rating: 9.1,
          showsContinuing: true,
        ),
      ),
    ]);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expectTextFits(find.textContaining('An artist with'));
    await expectAccessibleThroughout(tester);
    expect(
      find.bySemanticsLabel(
        RegExp('Orchestra, A long note.*Continuing.*Rating 9.1', dotAll: true),
      ),
      findsOneWidget,
    );
    semantics.dispose();
    await search.stop(tester);
  });

  testWidgets('an empty answer is explained and links to the guide', (
    tester,
  ) async {
    final browser = _Browser();
    final before = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = browser;
    addTearDown(() => UrlLauncherPlatform.instance = before);
    final search = await Search.start(tester, instances: {'Read': 'library'});
    await typeAndWait(tester, 'dracula');
    search['Read'].answer([]);
    await tester.pumpAndSettle();

    expect(
      find.text('Nothing found for "dracula".\n\nIt may be the metadata.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Read about this in the user guide'));
    await tester.pumpAndSettle();
    expect(browser.opened, ['https://docs.test/books']);

    await tester.tap(find.text('Books (0)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('may be the metadata'), findsOneWidget);
    await search.stop(tester);
  });

  testWidgets('no explanation when the server found something else', (
    tester,
  ) async {
    final search = await Search.start(tester, instances: {'Read': 'library'});
    await typeAndWait(tester, 'dracula');
    search['Read'].answer([
      AddCandidate(
        kind: MediaKind.book,
        title: 'Dracula',
        externalIds: const ExternalIds(foreignId: '1'),
        sourceByInstance: {search.ids['Read']!: const {}},
      ),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('Nothing found for "dracula".'), findsOneWidget);
    expect(find.textContaining('may be the metadata'), findsNothing);
    expect(find.text('Read about this in the user guide'), findsNothing);
    await search.stop(tester);
  });

  testWidgets('a failed search is not called empty, and shows its hint', (
    tester,
  ) async {
    final search = await Search.start(tester, instances: {'Read': 'library'});
    await typeAndWait(tester, 'dracula');
    search['Read'].fail(
      ServerError(statusCode: 503, hint: (_) => 'The source may be why.'),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('The source may be why.'), findsOneWidget);
    expect(find.textContaining('may be the metadata'), findsNothing);
    await search.stop(tester);
  });

  testWidgets('a book tells what tells it apart, read as one', (tester) async {
    final semantics = tester.ensureSemantics();
    final search = await Search.start(tester, instances: {'Read': 'library'});
    await typeAndWait(tester, 'dracula');
    search['Read'].answer([
      AddCandidate(
        kind: MediaKind.book,
        title: 'Dracula',
        parentTitle: 'Bram Stoker',
        year: 1897,
        externalIds: const ExternalIds(foreignId: '1'),
        sourceByInstance: {search.ids['Read']!: const {}},
        facts: const CandidateFacts(
          series: 'Dracula #1',
          disambiguation: 'Annotated',
          pageCount: 418,
          genres: ['Horror'],
          rating: 4,
          ratingScale: 5,
        ),
      ),
    ]);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Books (1)'));
    await tester.pumpAndSettle();

    expect(
      find.text('Dracula #1, Annotated, 418 pages, Horror'),
      findsOneWidget,
    );
    expect(find.text('Rating 4.0 of 5'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp(
          'Dracula.*Bram Stoker, 1897.*Dracula #1, Annotated, 418 pages, '
          'Horror. Rating 4.0 of 5',
          dotAll: true,
        ),
      ),
      findsOneWidget,
    );
    semantics.dispose();
    await search.stop(tester);
  });

  testWidgets('says that an id can be searched for', (tester) async {
    final search = await Search.start(tester, instances: {'Shows': 'shows'});

    expect(find.textContaining('tvdb:123, imdb:tt123 or tmdb:123'), findsOne);

    await typeAndWait(tester, 'zzz');
    search['Shows'].answer([]);
    await tester.pumpAndSettle();

    expect(find.textContaining('search by TVDB id'), findsOneWidget);
    expect(find.textContaining('tvdb:71663'), findsOneWidget);
    await search.stop(tester);
  });

  testWidgets('a search by id goes to the service as typed', (tester) async {
    final search = await Search.start(tester, instances: {'Shows': 'shows'});

    await typeAndWait(tester, 'imdb:tt0795176');

    expect(search['Shows'].terms, ['imdb:tt0795176']);
    search['Shows'].answer([]);
    await tester.pumpAndSettle();
    await search.stop(tester);
  });

  testWidgets('a result opens the add flow with every record of it', (
    tester,
  ) async {
    final search = await Search.start(tester);
    await typeAndWait(tester, 'alien');
    search['Films'].answer([
      search.movie('Films', 'Alien', 1, inLibrary: true),
    ]);
    search['Films 4K'].answer([search.movie('Films 4K', 'Alien', 1)]);
    search['Shows'].answer([]);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Alien'));
    await tester.pumpAndSettle();

    final message = find.widgetWithText(AppBar, 'Add');
    final extra = GoRouterState.of(tester.element(message)).extra;
    final candidate = (extra! as AddRequest).candidate;
    expect(candidate.externalIds.tmdbId, 1);
    expect(
      candidate.sourceByInstance.keys,
      unorderedEquals([search.ids['Films'], search.ids['Films 4K']]),
    );
    expect(candidate.existingRefs, [search.held('Films')]);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Alien'), findsOneWidget);
    expect(search['Films'].asked, hasLength(1));
    await search.stop(tester);
  });

  testWidgets('a request service merges by id; its own titles open there', (
    tester,
  ) async {
    final search = await Search.start(
      tester,
      instances: {'Films': 'movies', 'Wishes': 'requests'},
    );
    await typeAndWait(tester, 'alien');
    search['Wishes'].answerTitles([title('Alien', 1), title('Prometheus', 3)]);
    search['Films'].answer([search.movie('Films', 'Alien', 1)]);
    await tester.pumpAndSettle();

    expect(find.text('Alien'), findsOneWidget);
    expect(tab('Movies (2)'), findsOneWidget);
    expect(tab('Series (0)'), findsOneWidget);

    await tester.tap(find.text('Prometheus'));
    await tester.pumpAndSettle();
    expect(find.text('Wishes item 3 null'), findsOneWidget);
    search.app.services.navigator.router!.pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Alien'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Add'), findsOneWidget);
    await search.stop(tester);
  });

  testWidgets('the add screen follows the artwork preference', (tester) async {
    final search = await Search.start(tester, instances: {'Films': 'movies'});
    await typeAndWait(tester, 'alien');
    search['Films'].answer([
      search.movie(
        'Films',
        'Alien',
        1,
        images: [
          MediaImage(
            type: MediaImageType.poster,
            remoteUrl: Uri.parse('https://images.invalid/alien.jpg'),
          ),
        ],
      ),
    ]);
    await step(tester);
    await tester.tap(find.text('Alien'));
    await step(tester);
    await step(tester);
    expect(find.widgetWithText(AppBar, 'Add'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);

    await search.app.services.preferences.setLoadThirdPartyArtwork(false);
    await settle(tester);

    expect(find.byType(Image), findsNothing);
    await tester.pump(const Duration(seconds: 11));
    await search.stop(tester);
  });

  testWidgets('artwork of another host follows the preference', (tester) async {
    final search = await Search.start(tester, instances: {'Films': 'movies'});
    await typeAndWait(tester, 'alien');
    search['Films'].answer([
      search.movie(
        'Films',
        'Alien',
        1,
        images: [
          MediaImage(
            type: MediaImageType.poster,
            remoteUrl: Uri.parse('https://images.invalid/alien.jpg'),
          ),
        ],
      ),
    ]);
    await step(tester);
    expect(find.byType(Image), findsOneWidget);

    await search.app.services.preferences.setLoadThirdPartyArtwork(false);
    await settle(tester);

    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.movie_outlined), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
    await search.stop(tester);
  });

  testWidgets('a removed instance is searched no longer', (tester) async {
    final search = await Search.start(tester);
    await typeAndWait(tester, 'alien');
    search['Films'].answer([search.movie('Films', 'Alien', 1)]);
    search['Films 4K'].answer([search.movie('Films 4K', 'Aliens', 2)]);
    search['Shows'].answer([]);
    await tester.pumpAndSettle();

    await search.app.services.profiles.deleteInstance(search.ids['Films 4K']!);
    await settle(tester);

    expect(search['Films'].terms, ['alien', 'alien']);
    expect(search['Films 4K'].asked, hasLength(1));
    expect(find.text('Aliens'), findsNothing);
    await search.stop(tester);
  });

  testWidgets('a change of connection state does not search again', (
    tester,
  ) async {
    final search = await Search.start(tester, instances: {'Films': 'movies'});
    await typeAndWait(tester, 'alien');
    search['Films'].answer([search.movie('Films', 'Alien', 1)]);
    await tester.pumpAndSettle();

    search.app.services.registry.resetConnections();
    await settle(tester);

    expect(search['Films'].asked, hasLength(1));
    expect(find.text('Alien'), findsOneWidget);
    await search.stop(tester);
  });

  testWidgets('another profile is searched instead', (tester) async {
    final search = await Search.start(tester, instances: {'Films': 'movies'});
    await typeAndWait(tester, 'alien');
    final away = await search.app.addProfile('Away');
    search.ids['Cabin'] = await search.app.add(
      search.modules['movies']!,
      'Cabin',
      profileId: away,
    );

    unawaited(search.app.services.registry.switchTo(away));
    await settle(tester);

    expect(search['Cabin'].terms, ['alien']);
    search['Films'].answer([search.movie('Films', 'Alien', 1)]);
    search['Cabin'].answer([search.movie('Cabin', 'Aliens', 2)]);
    await tester.pumpAndSettle();
    expect(find.text('Alien'), findsNothing);
    expect(find.text('Aliens'), findsOneWidget);
    await search.stop(tester);
  });

  testWidgets('leaving while searching is quiet', (tester) async {
    final search = await Search.start(tester, instances: {'Films': 'movies'});
    await typeAndWait(tester, 'alien');
    await tester.pageBack();
    await tester.pumpAndSettle();

    search['Films'].answer([search.movie('Films', 'Alien', 1)]);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await search.stop(tester);
  });

  testWidgets('large text fits a small phone, with targets and labels', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = tester.ensureSemantics();
    final search = await Search.start(tester, size: const Size(320, 640));
    await typeAndWait(tester, 'alien');
    search['Films'].answer([
      search.movie(
        'Films',
        'A title long enough to need more than one line of a small phone',
        1,
        inLibrary: true,
      ),
    ]);
    search['Films 4K'].fail();
    search['Shows'].answer([
      search.series(
        'Shows',
        'A series with a name that needs more than one line',
        1,
        facts: const CandidateFacts(
          network: 'A network with a long name',
          seasonCount: 12,
          genres: ['Documentary', 'Nature', 'Science'],
          status: SeriesStatus.upcoming,
          rating: 8.2,
        ),
      ),
    ]);
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await expectAccessibleThroughout(tester);
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await expectAccessibleThroughout(tester);
    expect(
      find.bySemanticsLabel(RegExp('A title long.*In Films', dotAll: true)),
      findsOneWidget,
    );
    semantics.dispose();
    await search.stop(tester);
  });
}

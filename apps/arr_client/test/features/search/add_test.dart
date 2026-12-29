library;

import 'dart:async';

import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/features/search/add_request.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../app/fake_library.dart';
import '../../app/navigation_test.dart' show usePhone;
import '../../app/support.dart';
import '../../text_fits.dart';

const _title = 'Alien';

class _Server {
  _Server(this.kind);

  final MediaKind kind;

  Set<MediaKind>? kinds;

  int? held;

  ServiceFailure? findFailure;
  ServiceFailure? optionsFailure;

  List<ServerOption> options = [
    const ServerOption(
      kind: ServerOptionKind.rootFolder,
      id: 1,
      label: '/data/first',
      freeSpace: 1073741824,
    ),
    const ServerOption(
      kind: ServerOptionKind.rootFolder,
      id: 2,
      label: '/data/second',
    ),
    const ServerOption(
      kind: ServerOptionKind.qualityProfile,
      id: 3,
      label: 'Any',
    ),
    const ServerOption(
      kind: ServerOptionKind.qualityProfile,
      id: 4,
      label: 'HD',
    ),
    const ServerOption(kind: ServerOptionKind.tag, id: 7, label: 'kids'),
  ];

  var found = 0;
  var askedOptions = 0;
  final added = <(AddCandidate, AddChoices)>[];

  Completer<void>? gate;

  bool newAlbumsOnly = false;

  ServiceFailure? addFailure;

  ServiceFailure? searchFailure;

  void Function()? onAdd;
}

class _Lookup implements LookupProvider {
  _Lookup(this.server, this.instanceId);

  final _Server server;
  final String instanceId;

  ItemRef _ref(int id) =>
      ItemRef(instanceId: instanceId, kind: server.kind, remoteId: id);

  @override
  Set<MediaKind> get itemKinds => server.kinds ?? {server.kind};

  @override
  ServiceResult<List<AddCandidate>> lookup(String term) async => const Ok([]);

  @override
  ServiceResult<AddCandidate> find(AddCandidate candidate) async {
    server.found++;
    if (server.findFailure case final failure?) return Err(failure);
    return Ok(
      AddCandidate(
        kind: server.kind,
        title: candidate.title,
        externalIds: candidate.externalIds,
        existingRefs: [if (server.held case final id?) _ref(id)],
        sourceByInstance: {
          instanceId: {'foundThere': true},
        },
      ),
    );
  }

  @override
  ServiceResult<AddOptions> addOptions(MediaKind kind) async {
    server.askedOptions++;
    if (server.optionsFailure case final failure?) return Err(failure);
    return Ok(
      AddOptions(
        serverOptions: server.options,
        monitorOptions: [
          if (!server.newAlbumsOnly) ...[
            MonitorOption(
              id: 'first',
              label: (_) => 'Monitor first',
              description: (_) => 'Monitors the first one',
            ),
            MonitorOption(id: 'second', label: (_) => 'Monitor second'),
          ],
        ],
        monitorNewItemsOptions: kind == MediaKind.series
            ? [
                MonitorOption(
                  id: 'all',
                  label: (_) => 'All seasons',
                  description: (_) => 'Every new season is monitored',
                ),
                MonitorOption(id: 'none', label: (_) => 'No new seasons'),
              ]
            : kind == MediaKind.artist || server.newAlbumsOnly
            ? [
                MonitorOption(id: 'all', label: (_) => 'All new albums'),
                MonitorOption(id: 'none', label: (_) => 'No new albums'),
                MonitorOption(id: 'new', label: (_) => 'Only newer albums'),
              ]
            : kind == MediaKind.author || kind == MediaKind.book
            ? [
                MonitorOption(id: 'all', label: (_) => 'All new books'),
                MonitorOption(id: 'new', label: (_) => 'Only newer books'),
              ]
            : const [],
      ),
    );
  }

  @override
  ServiceResult<ItemRef> add(AddCandidate candidate, AddChoices choices) async {
    server.added.add((candidate, choices));
    server.onAdd?.call();
    await server.gate?.future;
    return switch (server.addFailure) {
      null => Ok(_ref(42)),
      final failure => Err(failure),
    };
  }
}

class _SearchingLookup extends _Lookup implements SearchAfterAdd {
  _SearchingLookup(super.server, super.instanceId);

  @override
  ServiceResult<AddedItem> addThenSearch(
    AddCandidate candidate,
    AddChoices choices,
  ) async => switch (await add(candidate, choices)) {
    Ok(:final value) => Ok(
      AddedItem(value, searchFailure: server.searchFailure),
    ),
    Err(:final error) => Err(error),
  };
}

class _ExplainedLookup extends _Lookup implements ExplainedLookup {
  _ExplainedLookup(super.server, super.instanceId);

  @override
  LocalizedText get emptyAnswerNote =>
      (_) => 'It may be the metadata.';

  @override
  Uri get helpPage => Uri.https('docs.test', '/books');
}

class _Library extends FakeLibrary {
  _Library(this.server, this.cache, {super.itemKind});

  final _Server server;
  final CacheScope cache;

  @override
  ServiceResult<LibraryItem> item(ItemRef ref) async => Ok(
    Movie(
      ref: ref,
      title: _title,
      sortTitle: 'alien',
      monitored: true,
      state: ItemState.downloaded,
      minimumAvailability: MinimumAvailability.released,
    ),
  );

  @override
  ServiceResult<void> delete(
    ItemRef ref, {
    required bool deleteFiles,
    required bool addImportExclusion,
  }) async {
    server.held = null;
    await cache.remove(ref.kind, ref.remoteId);
    return const Ok(null);
  }
}

class _Module extends FakeModule {
  _Module(super.id, this.servers, {super.itemKind})
    : super(offers: {CapabilityKind.library, CapabilityKind.lookup});

  final Map<String, _Server> servers;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final server = servers.putIfAbsent(
      context.instance.name,
      () => _Server(itemKind),
    );
    final Capability? found = switch (T) {
      const (LookupProvider) => switch (itemKind) {
        MediaKind.album => _SearchingLookup(server, context.instance.id),
        MediaKind.book => _ExplainedLookup(server, context.instance.id),
        _ => _Lookup(server, context.instance.id),
      },
      const (LibraryProvider) =>
        _Library(server, context.cache, itemKind: itemKind)
          ..route = (ref) => ModuleRoute(
            instanceId: ref.instanceId,
            path: '$id/items/${ref.remoteId}',
          ),
      _ => null,
    };
    return found as T?;
  }
}

class _Add {
  _Add._(this.app, this.servers);

  final TestApp app;
  final Map<String, _Server> servers;
  final ids = <String, String>{};

  static Future<_Add> start(
    WidgetTester tester, {
    List<String> films = const ['Films'],
    List<String> shows = const [],
    List<String> others = const [],
    MediaKind otherKind = MediaKind.album,
    Size size = const Size(400, 800),
  }) async {
    usePhone(tester, size);
    final servers = <String, _Server>{};
    final movies = _Module('movies', servers);
    final series = _Module('shows', servers, itemKind: MediaKind.series);
    final other = _Module('others', servers, itemKind: otherKind);
    final app = await TestApp.start(tester, modules: [movies, series, other]);
    final add = _Add._(app, servers);
    for (final name in films) {
      add.ids[name] = await app.add(movies, name);
      servers.putIfAbsent(name, () => _Server(MediaKind.movie));
    }
    for (final name in shows) {
      add.ids[name] = await app.add(series, name);
      servers.putIfAbsent(name, () => _Server(MediaKind.series));
    }
    for (final name in others) {
      add.ids[name] = await app.add(other, name);
      servers.putIfAbsent(name, () => _Server(otherKind));
    }
    await app.pump(tester);
    return add;
  }

  _Server operator [](String name) => servers[name]!;

  AddCandidate candidate({
    List<String> searched = const ['Films'],
    List<String> held = const [],
    MediaKind kind = MediaKind.movie,
  }) => AddCandidate(
    kind: kind,
    title: _title,
    year: 1979,
    overview: 'The crew of a ship answers a signal.',
    externalIds: const ExternalIds(tmdbId: 1, tvdbId: 2),
    existingRefs: [
      for (final name in held)
        ItemRef(instanceId: ids[name]!, kind: kind, remoteId: 5),
    ],
    sourceByInstance: {
      for (final name in searched) ids[name]!: {'searched': true},
    },
  );

  Future<void> open(WidgetTester tester, [AddCandidate? candidate]) async {
    unawaited(
      app.services.navigator.router!.push<void>(
        addLocation,
        extra: AddRequest(candidate ?? this.candidate()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<AddChoices?> remembered(WidgetTester tester, String name) async {
    AddChoices? choices;
    var read = false;
    unawaited(
      app.services.preferences.lastAddChoices(ids[name]!).then((value) {
        choices = value;
        read = true;
      }),
    );
    await settle(tester, until: () => read);
    return choices;
  }

  Future<void> stop(WidgetTester tester) => app.stop(tester);
}

Future<void> _openSheet(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(FilledButton, 'Add'));
  await tester.pumpAndSettle();
}

Future<void> _openForm(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(TextButton, 'Change'));
  await tester.pumpAndSettle();
}

Finder _button(String text) => find.widgetWithText(FilledButton, text);

Finder _sheetButton(String text) => find.descendant(
  of: find.byType(BottomSheet),
  matching: find.widgetWithText(FilledButton, text),
);

bool _enabled(WidgetTester tester, String text) =>
    tester.widget<FilledButton>(_sheetButton(text)).onPressed != null;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _send(WidgetTester tester, String name) async {
  await tester.tap(_sheetButton('Add to $name'));
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> _choose(WidgetTester tester, String from, String to) async {
  await _tap(tester, find.text(from));
  await tester.tap(find.text(to).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a book the server cannot look up again is explained', (
    tester,
  ) async {
    final add = await _Add.start(
      tester,
      films: const [],
      others: const ['Read'],
      otherKind: MediaKind.book,
    );
    add['Read'].findFailure = NotFound(hint: (_) => 'It may be the metadata.');
    await add.open(
      tester,
      add.candidate(kind: MediaKind.book, searched: const []),
    );
    await _openSheet(tester);

    expect(
      find.text('Read could not find this title.\nIt may be the metadata.'),
      findsOneWidget,
    );
    expect(find.text('Read about this in the user guide'), findsOneWidget);
    await add.stop(tester);
  });

  testWidgets('an add the server fails shows the hint and the guide', (
    tester,
  ) async {
    final add = await _Add.start(
      tester,
      films: const [],
      others: const ['Read'],
      otherKind: MediaKind.book,
    );
    add['Read'].addFailure = ServerError(
      statusCode: 500,
      hint: (_) => 'The source may be why.',
    );
    await add.open(
      tester,
      add.candidate(kind: MediaKind.book, searched: const ['Read']),
    );
    await _openSheet(tester);
    await _send(tester, 'Read');

    expect(find.textContaining('The source may be why.'), findsOneWidget);
    expect(find.text('Read about this in the user guide'), findsOneWidget);
    await add.stop(tester);
  });

  testWidgets('a hint about signing in does not link to the guide', (
    tester,
  ) async {
    final add = await _Add.start(
      tester,
      films: const [],
      others: const ['Read'],
      otherKind: MediaKind.book,
    );
    add['Read'].addFailure = AuthFailed(hint: (_) => 'Check the key.');
    await add.open(
      tester,
      add.candidate(kind: MediaKind.book, searched: const ['Read']),
    );
    await _openSheet(tester);
    await _send(tester, 'Read');

    expect(find.textContaining('Check the key.'), findsOneWidget);
    expect(find.text('Read about this in the user guide'), findsNothing);
    await add.stop(tester);
  });

  testWidgets('the details are shown before adding', (tester) async {
    final add = await _Add.start(tester);
    await add.open(tester);

    expect(find.text(_title), findsOneWidget);
    expect(find.text('1979'), findsOneWidget);
    expect(find.textContaining('answers a signal'), findsOneWidget);
    expect(find.text('Already added'), findsNothing);
    expect(add['Films'].found, 0);
    expect(add['Films'].askedOptions, 1);
    expect(add['Films'].added, isEmpty);
    await add.stop(tester);
  });

  testWidgets('adds with the first choices and remembers them', (tester) async {
    final add = await _Add.start(tester);
    await add.open(tester);
    await _openSheet(tester);

    expect(find.text('/data/first (1.0 GiB free)'), findsOneWidget);
    expect(find.text('Released'), findsOneWidget);
    expect(add['Films'].found, 0);

    await _send(tester, 'Films');

    final (candidate, choices) = add['Films'].added.single;
    expect(candidate.sourceByInstance[add.ids['Films']], {'searched': true});
    expect(choices.rootFolderId, 1);
    expect(choices.qualityProfileId, 3);
    expect(choices.monitorOptionId, 'first');
    expect(choices.searchNow, isTrue);
    expect(choices.minimumAvailability, MinimumAvailability.released);
    expect(choices.seriesType, isNull);
    expect(choices.seasonFolder, isNull);
    expect(choices.tagIds, isEmpty);
    expect(find.text('Added Alien to Films.'), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Open in Films'), findsOneWidget);
    expect(_button('Add'), findsNothing);
    expect((await add.remembered(tester, 'Films'))?.qualityProfileId, 3);

    await _tap(tester, find.text('Open in Films'));
    expect(find.text('Films item 42 null'), findsOneWidget);
    await add.stop(tester);
  });

  testWidgets('sends what was chosen and preselects it next time', (
    tester,
  ) async {
    final add = await _Add.start(tester);
    await add.open(tester);
    await _openSheet(tester);

    await _choose(tester, '/data/first (1.0 GiB free)', '/data/second');
    await _choose(tester, 'Any', 'HD');
    await _choose(tester, 'Monitor first', 'Monitor second');
    await _choose(tester, 'Released', 'In cinemas');
    await _tap(tester, find.text('Search for it now'));
    await _tap(tester, find.text('kids'));
    await _send(tester, 'Films');

    final (_, choices) = add['Films'].added.single;
    expect(choices.rootFolderId, 2);
    expect(choices.qualityProfileId, 4);
    expect(choices.monitorOptionId, 'second');
    expect(choices.minimumAvailability, MinimumAvailability.inCinemas);
    expect(choices.searchNow, isFalse);
    expect(choices.tagIds, {7});

    add.app.services.navigator.router!.pop();
    await tester.pumpAndSettle();
    await add.open(tester);
    await _openForm(tester);

    expect(add['Films'].found, 1);
    expect(find.text('/data/second'), findsOneWidget);
    expect(find.text('HD'), findsOneWidget);
    expect(find.text('Monitor second'), findsOneWidget);
    expect(find.text('In cinemas'), findsOneWidget);
    await add.stop(tester);
  });

  testWidgets('a remembered profile that is gone has to be chosen again', (
    tester,
  ) async {
    final add = await _Add.start(tester);
    var saved = false;
    unawaited(
      add.app.services.preferences
          .saveLastAddChoices(
            add.ids['Films']!,
            const AddChoices(
              rootFolderId: 2,
              qualityProfileId: 99,
              monitorOptionId: 'first',
              searchNow: true,
            ),
          )
          .then((_) => saved = true),
    );
    await settle(tester, until: () => saved);
    await add.open(tester);
    await _openSheet(tester);

    expect(find.textContaining('no longer has the quality'), findsOneWidget);
    expect(find.textContaining('no root folder'), findsNothing);
    expect(find.text('Any'), findsNothing);
    expect(_enabled(tester, 'Add to Films'), isFalse);

    await _tap(tester, find.byType(DropdownButton<int>).at(1));
    await tester.tap(find.text('HD').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('no longer has'), findsNothing);
    await _send(tester, 'Films');
    expect(add['Films'].added.single.$2.qualityProfileId, 4);
    expect(add['Films'].added.single.$2.rootFolderId, 2);
    await add.stop(tester);
  });

  testWidgets('asking again after a failed check keeps the choices', (
    tester,
  ) async {
    final add = await _Add.start(tester, films: ['Films', 'Films 4K']);
    add['Films'].addFailure = const OutcomeUnknown();
    add['Films'].findFailure = const Unreachable();
    await add.open(tester);
    await _openSheet(tester);
    await _choose(tester, '/data/first (1.0 GiB free)', '/data/second');
    await _choose(tester, 'Any', 'HD');
    await _tap(tester, find.text('Search for it now'));
    await _send(tester, 'Films');

    await _tap(tester, find.text('Retry'));
    await _choose(tester, 'Films', 'Films 4K');
    add['Films'].findFailure = null;
    await _choose(tester, 'Films 4K', 'Films');
    add['Films'].addFailure = null;
    await _send(tester, 'Films');

    final choices = add['Films'].added.last.$2;
    expect(choices.rootFolderId, 2);
    expect(choices.qualityProfileId, 4);
    expect(choices.searchNow, isFalse);
    await add.stop(tester);
  });

  testWidgets('a later visit does not offer what was added', (tester) async {
    final add = await _Add.start(tester, films: ['Films', 'Films 4K']);
    await add.open(tester);
    await _openSheet(tester);
    await _send(tester, 'Films');
    add['Films'].held = 42;

    await _openSheet(tester);
    expect(_button('Add to Films 4K'), findsOneWidget);
    add.app.services.navigator.router!.pop();
    await tester.pumpAndSettle();
    add.app.services.navigator.router!.pop();
    await tester.pumpAndSettle();

    await add.open(tester);
    expect(find.text('Already added'), findsOneWidget);
    expect(find.text('Open in Films'), findsOneWidget);
    expect(add['Films'].added, hasLength(1));
    await add.stop(tester);
  });

  testWidgets('a series has a type and season folders', (tester) async {
    final add = await _Add.start(tester, films: [], shows: ['Shows']);
    await add.open(
      tester,
      add.candidate(searched: ['Shows'], kind: MediaKind.series),
    );
    await _openSheet(tester);

    expect(find.text('Minimum availability'), findsNothing);
    await _choose(tester, 'Standard', 'Anime');
    await _tap(tester, find.text('Use season folders'));
    await _send(tester, 'Shows');

    final (_, choices) = add['Shows'].added.single;
    expect(choices.seriesType, SeriesType.anime);
    expect(choices.seasonFolder, isFalse);
    expect(choices.searchNow, isFalse);
    expect(choices.minimumAvailability, isNull);
    await add.stop(tester);
  });

  testWidgets('a series has the two searches and the new seasons', (
    tester,
  ) async {
    final add = await _Add.start(tester, films: [], shows: ['Shows']);
    await add.open(
      tester,
      add.candidate(searched: ['Shows'], kind: MediaKind.series),
    );
    await _openSheet(tester);

    expect(find.text('Search for it now'), findsNothing);
    expect(find.text('Search for missing episodes'), findsOneWidget);
    expect(find.text('Search for cutoff unmet episodes'), findsOneWidget);
    expect(find.text('Monitors the first one'), findsOneWidget);
    expect(find.text('Every new season is monitored'), findsOneWidget);
    await _tap(tester, find.text('Search for missing episodes'));
    await _tap(tester, find.text('Search for cutoff unmet episodes'));
    await _choose(tester, 'All seasons', 'No new seasons');
    await _send(tester, 'Shows');

    final (_, choices) = add['Shows'].added.single;
    expect(choices.searchNow, isTrue);
    expect(choices.searchForCutoffUnmet, isTrue);
    expect(choices.monitorNewItemsId, 'none');
    final remembered = await add.remembered(tester, 'Shows');
    expect(remembered?.searchForCutoffUnmet, isTrue);
    expect(remembered?.monitorNewItemsId, 'none');
    await add.stop(tester);
  });

  testWidgets('a movie has neither new seasons nor a cutoff search', (
    tester,
  ) async {
    final add = await _Add.start(tester);
    await add.open(tester);
    await _openSheet(tester);

    expect(find.text('Monitor new seasons'), findsNothing);
    expect(find.text('Search for cutoff unmet episodes'), findsNothing);
    expect(find.text('Search for it now'), findsOneWidget);
    await _send(tester, 'Films');

    final (_, choices) = add['Films'].added.single;
    expect(choices.monitorNewItemsId, isNull);
    expect(choices.searchForCutoffUnmet, isFalse);
    await add.stop(tester);
  });

  testWidgets('the details of a series say what tells it from another', (
    tester,
  ) async {
    final add = await _Add.start(tester, films: [], shows: ['Shows']);
    final found = add.candidate(searched: ['Shows'], kind: MediaKind.series);
    await add.open(
      tester,
      AddCandidate(
        kind: found.kind,
        title: found.title,
        year: found.year,
        externalIds: found.externalIds,
        sourceByInstance: found.sourceByInstance,
        facts: CandidateFacts(
          network: 'HBO',
          seasonCount: 3,
          genres: const ['Sci-fi'],
          status: SeriesStatus.upcoming,
          rating: 7.5,
          infoUrl: Uri.parse('https://www.thetvdb.com/?tvdbid=2&tab=series'),
        ),
      ),
    );

    expect(find.text('1979, HBO'), findsOneWidget);
    expect(find.text('3 seasons, Sci-fi'), findsOneWidget);
    expect(find.text('Upcoming'), findsOneWidget);
    expect(find.text('Rating 7.5'), findsOneWidget);
    expect(find.text('Open on TheTVDB'), findsOneWidget);
    await add.stop(tester);
  });

  testWidgets('the series sheet works at 200% text on a small phone', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final add = await _Add.start(
      tester,
      films: [],
      shows: ['Shows'],
      size: const Size(320, 640),
    );
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const tag = 'films the whole family likes to watch';
    add['Shows'].options = [
      ...add['Shows'].options,
      const ServerOption(kind: ServerOptionKind.tag, id: 9, label: tag),
    ];
    await add.open(
      tester,
      add.candidate(searched: ['Shows'], kind: MediaKind.series),
    );
    await _openSheet(tester);

    await _tap(tester, find.text(tag));
    expect(
      tester.widget<FilterChip>(find.widgetWithText(FilterChip, tag)).selected,
      isTrue,
    );
    expectChipLabelsFit(['kids', tag]);
    await tester.ensureVisible(find.text('Search for cutoff unmet episodes'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectAccessibleThroughout(tester);
    expect(find.bySemanticsLabel(RegExp('Monitor new seasons')), findsWidgets);
    semantics.dispose();
    await add.stop(tester);
  });

  const afterScan =
      'For a new artist, the search starts after the artist has been scanned, '
      'and leaves out an album that is not released yet.';

  testWidgets('an added album whose search may have started says only that', (
    tester,
  ) async {
    final add = await _Add.start(tester, films: [], others: ['Music']);
    final gate = add['Music'].gate = Completer<void>();
    add['Music'].searchFailure = const OutcomeUnknown();
    await add.open(
      tester,
      add.candidate(searched: ['Music'], kind: MediaKind.album),
    );
    await _openSheet(tester);
    await tester.tap(_button('Add to Music'));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(_button('Add'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    gate.complete();
    await settle(tester);
    await tester.pumpAndSettle();

    const unknown =
        'Added Alien to Music. The search may or may not have reached Music. '
        'It was not sent again. Check the queue before searching again.';
    for (final place in [BottomSheet, SnackBar]) {
      expect(
        find.descendant(of: find.byType(place), matching: find.text(unknown)),
        findsOneWidget,
        reason: '$place',
      );
    }
    expect(find.textContaining('did not start'), findsNothing);
    await add.stop(tester);
  });

  for (final there in [true, false]) {
    final found = there ? 'there' : 'not listed';
    testWidgets('a lost add that left the search out says so, $found', (
      tester,
    ) async {
      final add = await _Add.start(tester, films: [], others: ['Music']);
      add['Music'].addFailure = const OutcomeUnknown(searchNotSent: true);
      await add.open(
        tester,
        add.candidate(searched: ['Music'], kind: MediaKind.album),
      );
      await _openSheet(tester);
      if (there) add['Music'].held = 42;
      await _send(tester, 'Music');

      expect(
        find.textContaining(
          there ? 'Alien is on Music now.' : 'Music does not list it yet.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('The search was not sent.'), findsOneWidget);
      await add.stop(tester);
    });
  }

  testWidgets(
    'a lost add told after the sheet closed names the unsent search',
    (tester) async {
      final add = await _Add.start(tester, films: [], others: ['Music']);
      final gate = add['Music'].gate = Completer<void>();
      add['Music'].addFailure = const OutcomeUnknown(searchNotSent: true);
      await add.open(
        tester,
        add.candidate(searched: ['Music'], kind: MediaKind.album),
      );
      await _openSheet(tester);
      await tester.tap(_button('Add to Music'));
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(seconds: 1));

      gate.complete();
      await settle(tester);
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.textContaining('The search was not sent.'),
        ),
        findsOneWidget,
      );
      await add.stop(tester);
    },
  );

  testWidgets('an added album whose search did not start says so', (
    tester,
  ) async {
    final add = await _Add.start(tester, films: [], others: ['Music']);
    add['Music'].searchFailure = const Unreachable();
    await add.open(
      tester,
      add.candidate(searched: ['Music'], kind: MediaKind.album),
    );
    await _openSheet(tester);
    await _send(tester, 'Music');

    expect(add['Music'].added, hasLength(1));
    expect(
      find.textContaining(
        'Added Alien to Music, but the search did not start. ',
      ),
      findsWidgets,
    );
    expect(find.text('Added Alien to Music.'), findsNothing);
    await add.stop(tester);
  });

  testWidgets('an album says when its search starts', (tester) async {
    final add = await _Add.start(tester, films: [], others: ['Music']);
    add['Music'].options = [
      ...add['Music'].options,
      const ServerOption(
        kind: ServerOptionKind.metadataProfile,
        id: 9,
        label: 'Standard releases',
      ),
    ];
    await add.open(
      tester,
      add.candidate(searched: ['Music'], kind: MediaKind.album),
    );
    await _openSheet(tester);

    expect(find.text('Standard releases'), findsOneWidget);
    expect(
      find.textContaining('an artist the service already has'),
      findsOneWidget,
    );
    expect(find.text(afterScan), findsOneWidget);
    await _tap(tester, find.text('Search for it now'));
    expect(find.text(afterScan), findsNothing);
    await _tap(tester, find.text('Search for it now'));
    await _send(tester, 'Music');

    final (_, choices) = add['Music'].added.single;
    expect(choices.searchNow, isTrue);
    expect(choices.metadataProfileId, 9);
    await add.stop(tester);
  });

  for (final (kind, searches, note) in [
    (MediaKind.artist, false, null),
    (MediaKind.author, false, null),
    (MediaKind.book, true, 'an author the service already has'),
  ]) {
    testWidgets('adding an item of kind ${kind.name}', (tester) async {
      final add = await _Add.start(
        tester,
        films: [],
        others: ['Server'],
        otherKind: kind,
      );
      await add.open(tester, add.candidate(searched: ['Server'], kind: kind));
      await _openSheet(tester);

      expect(find.text(afterScan), findsNothing);
      expect(
        find.textContaining('the service already has'),
        note == null ? findsNothing : findsOneWidget,
      );
      if (note != null) expect(find.textContaining(note), findsOneWidget);
      await _send(tester, 'Server');

      expect(add['Server'].added.single.$2.searchNow, searches);
      await add.stop(tester);
    });
  }

  for (final (single, whole) in [
    (MediaKind.album, MediaKind.artist),
    (MediaKind.book, MediaKind.author),
  ]) {
    testWidgets('a search chosen for one ${single.name} is not carried to an '
        '${whole.name}', (tester) async {
      final add = await _Add.start(
        tester,
        films: [],
        others: ['Server'],
        otherKind: single,
      );
      add['Server'].kinds = {single, whole};
      await add.open(tester, add.candidate(searched: ['Server'], kind: single));
      await _openSheet(tester);
      await _choose(tester, 'Any', 'HD');
      await _send(tester, 'Server');
      expect(add['Server'].added.single.$2.searchNow, isTrue);
      expect((await add.remembered(tester, 'Server'))?.searchNow, isTrue);
      add.app.services.navigator.router!.pop();
      await tester.pumpAndSettle();

      await add.open(tester, add.candidate(searched: ['Server'], kind: whole));
      await _openSheet(tester);
      expect(find.text('HD'), findsOneWidget);
      await _send(tester, 'Server');

      final (candidate, choices) = add['Server'].added.last;
      expect(candidate.kind, whole);
      expect(choices.searchNow, isFalse);
      expect(choices.qualityProfileId, 4);
      await add.stop(tester);
    });
  }

  testWidgets('an artist offers what to do with new albums and sends it', (
    tester,
  ) async {
    final add = await _Add.start(
      tester,
      films: [],
      others: ['Music'],
      otherKind: MediaKind.artist,
    );
    await add.open(
      tester,
      add.candidate(searched: ['Music'], kind: MediaKind.artist),
    );
    await _openSheet(tester);

    expect(find.text('Monitor new albums'), findsOneWidget);
    expect(find.text('Monitor new seasons'), findsNothing);
    expect(find.text('All new albums'), findsOneWidget);
    await _choose(tester, 'All new albums', 'Only newer albums');
    await _send(tester, 'Music');

    final (_, choices) = add['Music'].added.single;
    expect(choices.monitorNewItemsId, 'new');
    final remembered = await add.remembered(tester, 'Music');
    expect(remembered?.monitorNewItemsId, 'new');
    await add.stop(tester);
  });

  for (final kind in [MediaKind.author, MediaKind.book]) {
    testWidgets('a ${kind.name} offers what to do with new books', (
      tester,
    ) async {
      final add = await _Add.start(
        tester,
        films: [],
        others: ['Server'],
        otherKind: kind,
      );
      await add.open(tester, add.candidate(searched: ['Server'], kind: kind));
      await _openSheet(tester);

      expect(find.text('Monitor new books'), findsOneWidget);
      expect(find.text('Monitor new seasons'), findsNothing);
      await _choose(tester, 'All new books', 'Only newer books');
      await _send(tester, 'Server');

      expect(add['Server'].added.single.$2.monitorNewItemsId, 'new');
      expect(
        (await add.remembered(tester, 'Server'))?.monitorNewItemsId,
        'new',
      );
      await add.stop(tester);
    });
  }

  testWidgets('a book starts with its first monitor choice and leaves the '
      'remembered one for authors', (tester) async {
    final add = await _Add.start(
      tester,
      films: [],
      others: ['Server'],
      otherKind: MediaKind.book,
    );
    add['Server'].kinds = {MediaKind.book, MediaKind.author};
    var saved = false;
    unawaited(
      add.app.services.preferences
          .saveLastAddChoices(
            add.ids['Server']!,
            const AddChoices(
              rootFolderId: 2,
              qualityProfileId: 4,
              monitorOptionId: 'second',
              searchNow: false,
            ),
          )
          .then((_) => saved = true),
    );
    await settle(tester, until: () => saved);
    await add.open(
      tester,
      add.candidate(searched: ['Server'], kind: MediaKind.book),
    );
    await _openSheet(tester);
    await _send(tester, 'Server');

    expect(add['Server'].added.single.$2.monitorOptionId, 'first');
    final remembered = await add.remembered(tester, 'Server');
    expect(remembered?.monitorOptionId, 'second');
    expect(remembered?.rootFolderId, 2);
    await add.stop(tester);
  });

  testWidgets('an album has no choice of new albums', (tester) async {
    final add = await _Add.start(tester, films: [], others: ['Music']);
    await add.open(
      tester,
      add.candidate(searched: ['Music'], kind: MediaKind.album),
    );
    await _openSheet(tester);

    expect(find.text('Monitor new albums'), findsNothing);
    await _send(tester, 'Music');

    expect(add['Music'].added.single.$2.monitorNewItemsId, isNull);
    await add.stop(tester);
  });

  testWidgets('an album may have only the choice of new albums', (
    tester,
  ) async {
    final add = await _Add.start(tester, films: [], others: ['Music']);
    await add.open(
      tester,
      add.candidate(searched: ['Music'], kind: MediaKind.album),
    );
    add['Music'].newAlbumsOnly = true;
    var saved = false;
    unawaited(
      add.app.services.preferences
          .saveLastAddChoices(
            add.ids['Music']!,
            const AddChoices(
              rootFolderId: 2,
              qualityProfileId: 4,
              monitorOptionId: 'second',
              monitorNewItemsId: 'none',
              searchNow: false,
            ),
          )
          .then((_) => saved = true),
    );
    await settle(tester, until: () => saved);
    await _openSheet(tester);

    expect(find.text('Monitor'), findsNothing);
    expect(find.text('Monitor new albums'), findsOneWidget);
    await _choose(tester, 'No new albums', 'Only newer albums');
    await _send(tester, 'Music');

    final (_, choices) = add['Music'].added.single;
    expect(choices.monitorNewItemsId, 'new');
    expect(choices.monitorOptionId, 'second');
    final remembered = await add.remembered(tester, 'Music');
    expect(remembered?.monitorOptionId, 'second');
    expect(remembered?.monitorNewItemsId, 'new');
    await add.stop(tester);
  });

  testWidgets('a search chosen for an artist is not preselected for the next', (
    tester,
  ) async {
    final add = await _Add.start(
      tester,
      films: [],
      others: ['Music'],
      otherKind: MediaKind.artist,
    );
    var saved = false;
    unawaited(
      add.app.services.preferences
          .saveLastAddChoices(
            add.ids['Music']!,
            const AddChoices(
              rootFolderId: 2,
              qualityProfileId: 4,
              monitorOptionId: 'second',
              searchNow: true,
            ),
          )
          .then((_) => saved = true),
    );
    await settle(tester, until: () => saved);
    await add.open(
      tester,
      add.candidate(searched: ['Music'], kind: MediaKind.artist),
    );
    await _openSheet(tester);
    await _send(tester, 'Music');

    final (_, choices) = add['Music'].added.single;
    expect(choices.searchNow, isFalse);
    expect(choices.rootFolderId, 2);
    expect(choices.monitorOptionId, 'second');
    await add.stop(tester);
  });

  testWidgets('an instance that has it offers to open it; another takes it', (
    tester,
  ) async {
    final add = await _Add.start(tester, films: ['Films', 'Films 4K']);
    add['Films'].held = 5;
    await add.open(tester, add.candidate(held: ['Films']));

    expect(find.text('Already added'), findsOneWidget);
    expect(find.text('Open in Films'), findsOneWidget);
    await _openSheet(tester);

    expect(add['Films 4K'].found, 1);
    expect(add['Films'].askedOptions, 0);
    await _choose(tester, 'Films 4K', 'Films (already has it)');
    expect(find.text('Films already has Alien.'), findsOneWidget);
    expect(find.textContaining('Add to'), findsNothing);

    await _choose(tester, 'Films (already has it)', 'Films 4K');
    await _send(tester, 'Films 4K');

    final (candidate, _) = add['Films 4K'].added.single;
    expect(candidate.sourceByInstance, {
      add.ids['Films 4K']: {'foundThere': true},
    });
    expect(add['Films'].added, isEmpty);
    await add.stop(tester);
  });

  testWidgets('when every instance has it there is nothing to add', (
    tester,
  ) async {
    final add = await _Add.start(tester);
    add['Films'].held = 5;
    await add.open(tester, add.candidate(held: ['Films']));

    expect(add['Films'].found, 1);
    expect(_button('Add'), findsNothing);
    expect(find.textContaining('already has it'), findsOneWidget);
    await add.stop(tester);
  });

  testWidgets('the end of the page stays above the system navigation bar', (
    tester,
  ) async {
    final add = await _Add.start(tester);
    tester.view.padding = FakeViewPadding(
      bottom: 48 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetPadding);
    add['Films'].held = 5;
    await add.open(tester, add.candidate(held: ['Films']));

    final page = tester.getRect(
      find.ancestor(
        of: find.textContaining('already has it'),
        matching: find.byType(ListView),
      ),
    );
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(page.bottom, screen.height - 48);
    await add.stop(tester);
  });

  testWidgets('what was deleted since the search can be added again', (
    tester,
  ) async {
    final add = await _Add.start(tester);
    await add.open(tester, add.candidate(held: ['Films']));

    expect(add['Films'].found, 1);
    expect(find.text('Already added'), findsNothing);
    expect(find.textContaining('already has it'), findsNothing);
    await _openSheet(tester);
    await _send(tester, 'Films');

    final (candidate, _) = add['Films'].added.single;
    expect(candidate.sourceByInstance[add.ids['Films']], {'foundThere': true});
    await add.stop(tester);
  });

  testWidgets('an item deleted from the screen opened through the page can be '
      'added again', (tester) async {
    final add = await _Add.start(tester);
    add['Films'].held = 5;
    await add.open(tester, add.candidate(held: ['Films']));
    expect(find.text('Already added'), findsOneWidget);

    await tester.tap(find.text('Open in Films'));
    await tester.pumpAndSettle();
    final ref = ItemRef(
      instanceId: add.ids['Films']!,
      kind: MediaKind.movie,
      remoteId: 5,
    );
    unawaited(
      add.app.services.registry.scope!
          .instance(ref.instanceId)!
          .context
          .navigator
          .openDelete(ref),
    );
    await tester.pumpAndSettle();
    await tester.tap(_button('Delete movie'));
    await tester.pumpAndSettle();
    add.app.services.navigator.router!.pop();
    await tester.pumpAndSettle();

    expect(find.text('Already added'), findsNothing);
    expect(find.text('Open in Films'), findsNothing);
    expect(_button('Add'), findsOneWidget);
    await add.stop(tester);
  });

  testWidgets('one that cannot confirm what it has is not refused', (
    tester,
  ) async {
    final add = await _Add.start(tester);
    add['Films'].findFailure = const Unreachable();
    await add.open(tester, add.candidate(held: ['Films']));

    expect(find.textContaining('already has it'), findsNothing);
    await _openSheet(tester);
    expect(find.textContaining('did not answer'), findsOneWidget);
    expect(find.textContaining('Add to'), findsNothing);

    add['Films'].findFailure = null;
    add['Films'].held = 5;
    await _tap(tester, find.text('Retry'));
    expect(find.text('Films already has Alien.'), findsOneWidget);
    expect(add['Films'].added, isEmpty);
    await add.stop(tester);
  });

  testWidgets('without a service that can add it says so', (tester) async {
    final add = await _Add.start(tester);
    await add.open(tester, add.candidate(searched: [], kind: MediaKind.series));

    expect(find.textContaining('No service in this profile'), findsOneWidget);
    expect(_button('Add'), findsNothing);
    await add.stop(tester);
  });

  testWidgets('a lookup that fails can be retried', (tester) async {
    final add = await _Add.start(tester);
    add['Films'].findFailure = const NotFound();
    await add.open(tester, add.candidate(searched: []));
    await _openSheet(tester);

    expect(find.text('Films could not find this title.'), findsOneWidget);
    add['Films'].findFailure = const Unreachable();
    await _tap(tester, find.text('Retry'));
    expect(find.textContaining('did not answer'), findsOneWidget);

    add['Films'].findFailure = null;
    add['Films'].optionsFailure = const AuthFailed();
    await _tap(tester, find.text('Retry'));
    expect(find.textContaining('sign-in was rejected'), findsOneWidget);

    add['Films'].optionsFailure = null;
    await _tap(tester, find.text('Retry'));
    expect(_enabled(tester, 'Add to Films'), isTrue);
    await add.stop(tester);
  });

  testWidgets('without a root folder nothing can be added', (tester) async {
    final add = await _Add.start(tester);
    add['Films'].options.removeWhere(
      (option) => option.kind == ServerOptionKind.rootFolder,
    );
    await add.open(tester);
    await _openSheet(tester);

    expect(find.textContaining('no root folder'), findsOneWidget);
    expect(_enabled(tester, 'Add to Films'), isFalse);
    await add.stop(tester);
  });

  testWidgets('a double tap sends once', (tester) async {
    final add = await _Add.start(tester);
    final gate = add['Films'].gate = Completer<void>();
    await add.open(tester);
    await _openSheet(tester);

    await tester.tap(_button('Add to Films'));
    await tester.tap(_button('Add to Films'));
    await tester.pump();
    expect(_enabled(tester, 'Adding to Films'), isFalse);
    expect(
      tester
          .widget<DropdownButton<String>>(
            find.byType(DropdownButton<String>).first,
          )
          .onChanged,
      isNull,
    );

    gate.complete();
    await settle(tester);
    await tester.pumpAndSettle();
    expect(add['Films'].added, hasLength(1));
    await add.stop(tester);
  });

  testWidgets('leaving while it is sent neither sends again nor loses the '
      'outcome', (tester) async {
    final add = await _Add.start(tester);
    final gate = add['Films'].gate = Completer<void>();
    await add.open(tester);
    await _openSheet(tester);
    await tester.tap(_button('Add to Films'));
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    await add.open(tester);
    await tester.tap(_button('Add'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(_enabled(tester, 'Adding to Films'), isFalse);

    add['Films'].held = 42;
    gate.complete();
    await settle(tester);
    await tester.pumpAndSettle();

    expect(add['Films'].added, hasLength(1));
    expect(find.text('Films already has Alien.'), findsOneWidget);
    expect((await add.remembered(tester, 'Films'))?.rootFolderId, 1);
    await add.stop(tester);
  });

  testWidgets('a failure after the sheet is closed is still told', (
    tester,
  ) async {
    final add = await _Add.start(tester);
    final gate = add['Films'].gate = Completer<void>();
    add['Films'].addFailure = const Unreachable();
    await add.open(tester);
    await _openSheet(tester);
    await tester.tap(_button('Add to Films'));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));

    gate.complete();
    await settle(tester);
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Alien on Films: The server did not'),
      findsOneWidget,
    );
    await add.stop(tester);
  });

  testWidgets('added elsewhere meanwhile: says so and offers to open', (
    tester,
  ) async {
    final add = await _Add.start(tester);
    add['Films'].addFailure = const Conflict();
    add['Films'].onAdd = () => add['Films'].held = 9;
    await add.open(tester);
    await _openSheet(tester);
    await _send(tester, 'Films');

    expect(find.text('Films already has Alien.'), findsOneWidget);
    expect(add['Films'].added, hasLength(1));
    expect(await add.remembered(tester, 'Films'), isNull);

    await _tap(tester, find.widgetWithText(FilledButton, 'Open in Films'));
    expect(find.text('Films item 9 null'), findsOneWidget);
    add.app.services.navigator.router!.pop();
    await tester.pumpAndSettle();
    expect(find.text('Already added'), findsOneWidget);
    await add.stop(tester);
  });

  testWidgets('a conflict about something else is said as such', (
    tester,
  ) async {
    final add = await _Add.start(tester);
    add['Films'].addFailure = const Conflict();
    await add.open(tester);
    await _openSheet(tester);
    await _send(tester, 'Films');

    expect(find.textContaining('clashes with'), findsOneWidget);
    expect(add['Films'].added, hasLength(1));
    await add.stop(tester);
  });

  testWidgets('an unknown outcome is reported, checked and not sent again', (
    tester,
  ) async {
    final add = await _Add.start(tester);
    add['Films'].addFailure = const OutcomeUnknown();
    await add.open(tester);
    await _openSheet(tester);
    await _send(tester, 'Films');

    expect(find.textContaining('may or may not'), findsOneWidget);
    expect(find.textContaining('does not list it yet'), findsOneWidget);
    expect(add['Films'].found, 1);
    expect(add['Films'].added, hasLength(1));
    expect(_enabled(tester, 'Add to Films'), isTrue);
    await add.stop(tester);
  });

  testWidgets('an unknown outcome that did add it offers to open it', (
    tester,
  ) async {
    final add = await _Add.start(tester);
    add['Films'].addFailure = const OutcomeUnknown();
    add['Films'].onAdd = () => add['Films'].held = 11;
    await add.open(tester);
    await _openSheet(tester);
    await _send(tester, 'Films');

    expect(find.text('Alien is on Films now.'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Open in Films'), findsOneWidget);
    expect(add['Films'].added, hasLength(1));
    await add.stop(tester);
  });

  testWidgets('an unknown outcome that cannot be checked offers no add', (
    tester,
  ) async {
    final add = await _Add.start(tester);
    add['Films'].addFailure = const OutcomeUnknown();
    add['Films'].findFailure = const Unreachable();
    await add.open(tester);
    await _openSheet(tester);
    await _send(tester, 'Films');

    expect(find.textContaining('may or may not'), findsOneWidget);
    expect(find.textContaining('did not answer'), findsOneWidget);
    expect(find.textContaining('Add to'), findsNothing);

    add['Films'].findFailure = null;
    await _tap(tester, find.text('Retry'));
    expect(find.textContaining('may or may not'), findsOneWidget);
    expect(_enabled(tester, 'Add to Films'), isTrue);
    expect(add['Films'].added, hasLength(1));
    await add.stop(tester);
  });

  testWidgets('a root folder gone while sending is named, not replaced', (
    tester,
  ) async {
    final add = await _Add.start(tester);
    add['Films'].addFailure = const Validation([]);
    add['Films'].onAdd = () =>
        add['Films'].options.removeWhere((option) => option.id == 1);
    await add.open(tester);
    await _openSheet(tester);
    await _choose(tester, 'Any', 'HD');
    await _send(tester, 'Films');

    expect(find.textContaining('rejected'), findsNothing);
    expect(find.textContaining('no longer has the root'), findsOneWidget);
    expect(find.text('/data/second'), findsNothing);
    expect(find.text('HD'), findsOneWidget);
    expect(_enabled(tester, 'Add to Films'), isFalse);
    expect(add['Films'].askedOptions, 2);
    await add.stop(tester);
  });

  testWidgets('refused values are said and the choices kept', (tester) async {
    final add = await _Add.start(tester);
    add['Films'].addFailure = const Validation(['Path is taken']);
    await add.open(tester);
    await _openSheet(tester);
    await _choose(tester, 'Any', 'HD');
    await _send(tester, 'Films');

    expect(find.textContaining('Path is taken'), findsOneWidget);
    expect(find.text('HD'), findsOneWidget);
    expect(_enabled(tester, 'Add to Films'), isTrue);
    await add.stop(tester);
  });

  testWidgets('a service not ready says why and can be asked again', (
    tester,
  ) async {
    final add = await _Add.start(tester);
    add['Films'].addFailure = NotReady((_) => 'Still scanning; nothing sent.');
    await add.open(tester);
    await _openSheet(tester);
    await _choose(tester, 'Any', 'HD');
    await _send(tester, 'Films');

    expect(find.text('Still scanning; nothing sent.'), findsOneWidget);
    expect(find.text('HD'), findsOneWidget);
    expect(_enabled(tester, 'Add to Films'), isTrue);
    expect(add['Films'].added, hasLength(1));
    await add.stop(tester);
  });

  testWidgets('works at 200% text and says what its controls are', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final add = await _Add.start(
      tester,
      films: ['Films', 'A server with a rather long name'],
      size: const Size(320, 640),
    );
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    add['Films'].held = 5;
    await add.open(tester, add.candidate(held: ['Films']));
    expect(tester.takeException(), isNull);
    await expectAccessibleThroughout(tester);

    await _openSheet(tester);
    expect(tester.takeException(), isNull);
    expect(find.bySemanticsLabel(RegExp('Root folder')), findsOneWidget);
    await tester.ensureVisible(find.text('Search for it now'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectAccessibleThroughout(tester);
    expect(_button('Add to A server with a rather long name'), findsOneWidget);
    semantics.dispose();
    await add.stop(tester);
  });
}

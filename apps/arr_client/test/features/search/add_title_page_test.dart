library;

import 'dart:async';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/app/navigation/router.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/app/slots/cast_and_trailer_slot.dart';
import 'package:arr_client/app/slots/more_like_this_slot.dart';
import 'package:arr_client/features/search/add/add_bar.dart';
import 'package:arr_client/features/search/add/add_screen.dart';
import 'package:arr_client/features/search/add_request.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/navigation_test.dart' show usePhone;
import '../../app/support.dart';
import '../discover/support.dart';

const _title = 'Alien';

const _overview = 'The crew of a ship answers a signal.';

class _Server {
  _Server(this.kind);

  final MediaKind kind;

  int? held;

  var monitors = true;

  ServiceFailure? optionsFailure;

  Completer<void>? optionsGate;

  ServiceFailure? addFailure;

  var askedOptions = 0;

  var found = 0;

  Completer<void>? findGate;

  final added = <AddChoices>[];

  Completer<void>? gate;

  final options = [
    const ServerOption(
      kind: ServerOptionKind.rootFolder,
      id: 1,
      label: '/data/first',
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
}

class _Lookup implements LookupProvider {
  _Lookup(this.server, this.instanceId);

  final _Server server;

  final String instanceId;

  @override
  Set<MediaKind> get itemKinds => {server.kind};

  @override
  ServiceResult<List<AddCandidate>> lookup(String term) async => const Ok([]);

  @override
  ServiceResult<AddCandidate> find(AddCandidate candidate) async {
    server.found++;
    await server.findGate?.future;
    return Ok(candidate);
  }

  @override
  ServiceResult<AddOptions> addOptions(MediaKind kind) async {
    server.askedOptions++;
    await server.optionsGate?.future;
    if (server.optionsFailure case final failure?) return Err(failure);
    return Ok(
      AddOptions(
        serverOptions: server.options,
        monitorOptions: [
          if (server.monitors) ...[
            MonitorOption(id: 'first', label: (_) => 'Monitor first'),
            MonitorOption(id: 'second', label: (_) => 'Monitor second'),
          ],
        ],
        monitorNewItemsOptions: kind == MediaKind.series
            ? [
                MonitorOption(id: 'all', label: (_) => 'All seasons'),
                MonitorOption(id: 'none', label: (_) => 'No new seasons'),
              ]
            : const [],
      ),
    );
  }

  @override
  ServiceResult<ItemRef> add(AddCandidate candidate, AddChoices choices) async {
    server.added.add(choices);
    await server.gate?.future;
    return switch (server.addFailure) {
      null => Ok(
        ItemRef(instanceId: instanceId, kind: server.kind, remoteId: 42),
      ),
      final failure => Err(failure),
    };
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
      const (LookupProvider) => _Lookup(server, context.instance.id),
      const (LibraryProvider) =>
        FakeLibrary(itemKind: itemKind)
          ..route = (ref) => ModuleRoute(
            instanceId: ref.instanceId,
            path: '$id/items/${ref.remoteId}',
          ),
      _ => null,
    };
    return found as T?;
  }
}

class _Seerr extends FakeSeerr implements TitleCast {
  final reads = <DiscoveryRef>[];

  var shortNames = false;

  @override
  ServiceResult<TitleCastAndTrailer> castAndTrailer(DiscoveryRef ref) async {
    reads.add(ref);
    return Ok(
      TitleCastAndTrailer(
        cast: [
          for (var i = 1; i <= 3; i++)
            CastCredit(
              name: shortNames ? 'Al' : 'Actor $i',
              character: shortNames ? null : 'Role $i',
              route: ModuleRoute(
                instanceId: instanceId,
                path: 'seerr/items/person-$i',
              ),
            ),
        ],
        trailer: Uri.parse('https://www.youtube.com/watch?v=zyxWVU-987'),
      ),
    );
  }
}

class _SeerrModule extends FakeModule {
  _SeerrModule(this.seerr)
    : super(
        'seerr',
        offers: {CapabilityKind.discovery},
        category: ModuleCategory.requests,
      );

  final _Seerr seerr;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (DiscoveryProvider) => seerr..instanceId = context.instance.id,
      _ => null,
    };
    return found as T?;
  }
}

MediaImage _picture(MediaImageType type, String path) => MediaImage(
  type: type,
  remoteUrl: Uri.parse('https://image.tmdb.org/t/p/w500/$path.jpg'),
);

class _Page {
  _Page(this.app, this.servers, this.ids, this.seerr, [this.router]);

  final GoRouter? router;

  final TestApp app;

  final Map<String, _Server> servers;

  final Map<String, String> ids;

  final _Seerr? seerr;

  _Server operator [](String name) => servers[name]!;

  AddCandidate candidate({
    MediaKind kind = MediaKind.movie,
    List<String> held = const [],
    bool pictures = false,
  }) => AddCandidate(
    kind: kind,
    title: _title,
    year: 1979,
    overview: _overview,
    externalIds: const ExternalIds(tmdbId: 1, tvdbId: 2),
    images: [
      if (pictures) ...[
        _picture(MediaImageType.poster, 'poster'),
        _picture(MediaImageType.fanart, 'fanart'),
      ],
    ],
    existingRefs: [
      for (final name in held)
        ItemRef(instanceId: ids[name]!, kind: kind, remoteId: 5),
    ],
    sourceByInstance: {
      for (final id in ids.values) id: {'searched': true},
    },
  );

  Future<void> remember(
    WidgetTester tester,
    String name,
    AddChoices choices,
  ) async {
    var saved = false;
    unawaited(
      app.services.preferences
          .saveLastAddChoices(ids[name]!, choices)
          .then((_) => saved = true),
    );
    await settle(tester, until: () => saved);
  }

  Future<void> open(
    WidgetTester tester, {
    AddCandidate? candidate,
    String? artworkOf,
  }) async {
    unawaited(
      (router ?? app.services.navigator.router!).push<void>(
        addLocation,
        extra: AddRequest(
          candidate ?? this.candidate(),
          artworkInstanceId: artworkOf == null ? null : ids[artworkOf],
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> stop(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(seconds: 11));
    await app.stop(tester);
  }
}

Future<_Page> _start(
  WidgetTester tester, {
  List<String> films = const ['Films'],
  List<String> shows = const [],
  bool withSeerr = false,
  bool artwork = false,
  Size size = const Size(400, 800),
  AppThemeMode theme = AppThemeMode.light,
  bool trueBlack = false,
  bool rtl = false,
  List<String> disabledFilms = const [],
}) async {
  usePhone(tester, size);
  final servers = <String, _Server>{};
  final movies = _Module('movies', servers);
  final series = _Module('shows', servers, itemKind: MediaKind.series);
  final seerr = _Seerr();
  final seerrModule = _SeerrModule(seerr);
  final app = await TestApp.start(
    tester,
    modules: [movies, series, seerrModule],
    themeMode: theme,
  );
  final ids = <String, String>{};
  for (final name in films) {
    ids[name] = await app.add(movies, name);
    servers.putIfAbsent(name, () => _Server(MediaKind.movie));
  }
  for (final name in disabledFilms) {
    ids[name] = await app.add(movies, name, enabled: false);
    servers.putIfAbsent(name, () => _Server(MediaKind.movie));
  }
  for (final name in shows) {
    ids[name] = await app.add(series, name);
    servers.putIfAbsent(name, () => _Server(MediaKind.series));
  }
  if (withSeerr) {
    await app.add(seerrModule, 'Seerr');
    seerr.similars[1] = pageOf([
      title(11, name: 'Up', type: DiscoveryMediaType.movie),
    ]);
  }
  await app.services.preferences.setLoadThirdPartyArtwork(artwork);
  await app.services.preferences.setTrueBlack(trueBlack);
  GoRouter? router;
  if (rtl) {
    router = createRouter(app.services.modules);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appServicesProvider.overrideWithValue(app.services)],
        retry: (_, _) => null,
        child: MaterialApp.router(
          theme: ArrTheme.light(),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          routerConfig: router,
        ),
      ),
    );
    await settle(tester);
    await tester.pumpAndSettle();
  } else {
    await app.pump(tester);
  }
  return _Page(app, servers, ids, withSeerr ? seerr : null, router);
}

const _remembered = AddChoices(
  rootFolderId: 2,
  qualityProfileId: 4,
  monitorOptionId: 'second',
  searchNow: false,
  minimumAvailability: MinimumAvailability.inCinemas,
  tagIds: {7},
);

const _rememberedSeries = AddChoices(
  rootFolderId: 2,
  qualityProfileId: 4,
  monitorOptionId: 'second',
  searchNow: true,
  seriesType: SeriesType.anime,
  seasonFolder: false,
  monitorNewItemsId: 'none',
  tagIds: {7},
);

const _plan = 'In /data/second, HD, Monitor second, no search yet';

Finder _filled(String text) => find.widgetWithText(FilledButton, text);

Finder _sheetFilled(String text) => find.descendant(
  of: find.byType(BottomSheet),
  matching: find.widgetWithText(FilledButton, text),
);

Finder get _change => find.widgetWithText(TextButton, 'Change');

Finder get _plainAdd => _filled('Add');

Finder get _sheet => find.byType(BottomSheet);

bool _fetchesFromNetwork(ImageProvider<Object> provider) {
  var inner = provider;
  while (inner is ResizeImage) {
    inner = inner.imageProvider;
  }
  return inner is! AssetImage && inner is! MemoryImage;
}

int _networkPictures(WidgetTester tester) {
  var count = 0;
  void scan(Element element) {
    final widget = element.widget;
    if (widget is Image && _fetchesFromNetwork(widget.image)) count++;
    if (widget is FadeInImage && _fetchesFromNetwork(widget.image)) count++;
    if (widget is DecoratedBox) {
      final image = widget.decoration is BoxDecoration
          ? (widget.decoration as BoxDecoration).image
          : null;
      if (image != null && _fetchesFromNetwork(image.image)) count++;
    }
    element.visitChildren(scan);
  }

  tester.binding.rootElement!.visitChildren(scan);
  return count;
}

void _expectParagraphsFit(WidgetTester tester) {
  expect(tester.takeException(), isNull);
  expectTextFits(find.byType(RichText));
  for (final element in find.byType(RichText).evaluate()) {
    final paragraph = element.renderObject;
    if (paragraph is! RenderParagraph) continue;
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason:
          '"${paragraph.text.toPlainText()}" is cut off by a line limit at '
          '${tester.platformDispatcher.textScaleFactor}x',
    );
  }
}

Future<void> _fitsThroughout(WidgetTester tester) async {
  final list = find.byType(Scrollable).first;
  final position = tester.state<ScrollableState>(list).position;
  position.jumpTo(position.minScrollExtent);
  await tester.pumpAndSettle();
  for (var page = 0; page < 40; page++) {
    _expectParagraphsFit(tester);
    final before = position.pixels;
    await tester.drag(list, const Offset(0, -250));
    await tester.pumpAndSettle();
    if (position.pixels == before) break;
  }
  _expectParagraphsFit(tester);
}

void main() {
  testWidgets('one tap adds with exactly the remembered choices, once', (
    tester,
  ) async {
    final page = await _start(tester);
    await page.remember(tester, 'Films', _remembered);
    await page.open(tester);

    expect(_filled('Add to Films'), findsOneWidget);
    expect(find.text(_plan), findsOneWidget);
    expect(_plainAdd, findsNothing);
    expect(page['Films'].added, isEmpty);

    await tester.tap(_filled('Add to Films'));
    await settle(tester);
    await tester.pumpAndSettle();

    final choices = page['Films'].added.single;
    expect(choices.rootFolderId, 2);
    expect(choices.qualityProfileId, 4);
    expect(choices.monitorOptionId, 'second');
    expect(choices.searchNow, isFalse);
    expect(choices.minimumAvailability, MinimumAvailability.inCinemas);
    expect(choices.tagIds, {7});
    expect(choices.seriesType, isNull);
    expect(choices.seasonFolder, isNull);
    expect(find.text('Added Alien to Films.'), findsOneWidget);
    expect(_sheet, findsNothing);
    expect(find.byType(AddScreen), findsOneWidget);
    expect(find.text('Open in Films'), findsOneWidget);
    expect(_filled('Add to Films'), findsNothing);
    expect(_change, findsNothing);
    await page.stop(tester);
  });

  testWidgets('one tap on a series sends the remembered series choices', (
    tester,
  ) async {
    final page = await _start(tester, films: [], shows: ['Shows']);
    await page.remember(tester, 'Shows', _rememberedSeries);
    await page.open(tester, candidate: page.candidate(kind: MediaKind.series));

    expect(
      find.text('In /data/second, HD, Monitor second, search now'),
      findsOneWidget,
    );
    await tester.tap(_filled('Add to Shows'));
    await settle(tester);
    await tester.pumpAndSettle();

    final choices = page['Shows'].added.single;
    expect(choices.rootFolderId, 2);
    expect(choices.qualityProfileId, 4);
    expect(choices.monitorOptionId, 'second');
    expect(choices.searchNow, isTrue);
    expect(choices.seriesType, SeriesType.anime);
    expect(choices.seasonFolder, isFalse);
    expect(choices.monitorNewItemsId, 'none');
    expect(choices.tagIds, {7});
    expect(choices.minimumAvailability, isNull);
    expect(find.text('Added Alien to Shows.'), findsOneWidget);
    await page.stop(tester);
  });

  testWidgets('a double tap sends once and the button says it is adding', (
    tester,
  ) async {
    final page = await _start(tester);
    await page.remember(tester, 'Films', _remembered);
    page['Films'].gate = Completer<void>();
    await page.open(tester);

    await tester.tap(_filled('Add to Films'));
    await tester.tap(_filled('Add to Films'), warnIfMissed: false);
    await tester.pump();
    expect(page['Films'].added, hasLength(1));
    expect(
      tester.widget<FilledButton>(_filled('Adding to Films')).onPressed,
      isNull,
    );
    expect(tester.widget<TextButton>(_change).onPressed, isNull);

    page['Films'].gate!.complete();
    await settle(tester);
    await tester.pumpAndSettle();
    expect(page['Films'].added, hasLength(1));
    expect(find.text('Open in Films'), findsOneWidget);
    await page.stop(tester);
  });

  testWidgets('the plain words say what a tap will use, before the tap', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final page = await _start(tester);
    await page.remember(tester, 'Films', _remembered);
    await page.open(tester);

    final plan = find.text(_plan);
    expect(plan, findsOneWidget);
    expect(tester.getTopLeft(plan).dy, lessThan(tester.getTopLeft(_change).dy));
    expect(
      tester.getTopLeft(_change).dy,
      lessThan(tester.getTopLeft(_filled('Add to Films')).dy),
    );
    expect(
      find.bySemanticsLabel('Change where and how Alien is added'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Add to Films'), findsOneWidget);
    expect(find.bySemanticsLabel(_plan), findsOneWidget);
    semantics.dispose();
    await page.stop(tester);
  });

  testWidgets('a first add with nothing remembered opens the form', (
    tester,
  ) async {
    final page = await _start(tester);
    await page.open(tester);

    expect(_plainAdd, findsOneWidget);
    expect(_filled('Add to Films'), findsNothing);
    expect(_change, findsNothing);
    expect(find.textContaining('In /data'), findsNothing);

    await tester.tap(_plainAdd);
    await tester.pumpAndSettle();
    expect(_sheet, findsOneWidget);
    expect(page['Films'].added, isEmpty);
    await page.stop(tester);
  });

  for (final (name, choices) in [
    (
      'root folder',
      const AddChoices(
        rootFolderId: 99,
        qualityProfileId: 4,
        monitorOptionId: 'second',
        searchNow: true,
      ),
    ),
    (
      'quality profile',
      const AddChoices(
        rootFolderId: 2,
        qualityProfileId: 99,
        monitorOptionId: 'second',
        searchNow: true,
      ),
    ),
  ]) {
    testWidgets('a remembered $name that is gone opens the form, not a tap', (
      tester,
    ) async {
      final page = await _start(tester);
      await page.remember(tester, 'Films', choices);
      await page.open(tester);

      expect(_plainAdd, findsOneWidget);
      expect(_filled('Add to Films'), findsNothing);
      expect(find.textContaining('In /data'), findsNothing);
      expect(_change, findsNothing);

      await tester.tap(_plainAdd);
      await tester.pumpAndSettle();
      expect(find.textContaining('no longer has'), findsOneWidget);
      expect(page['Films'].added, isEmpty);
      await page.stop(tester);
    });
  }

  testWidgets('Change opens the form with the remembered choices chosen', (
    tester,
  ) async {
    final page = await _start(tester);
    await page.remember(tester, 'Films', _remembered);
    await page.open(tester);

    await tester.tap(_change);
    await tester.pumpAndSettle();

    expect(_sheet, findsOneWidget);
    expect(find.text('/data/second'), findsOneWidget);
    expect(find.text('HD'), findsOneWidget);
    expect(find.text('Monitor second'), findsOneWidget);
    expect(find.text('In cinemas'), findsOneWidget);
    expect(page['Films'].added, isEmpty);
    expect(page['Films'].askedOptions, 1);
    await page.stop(tester);
  });

  testWidgets(
    'a change made in the form is what the next tap uses, said first',
    (tester) async {
      final page = await _start(tester);
      await page.remember(tester, 'Films', _remembered);
      await page.open(tester);

      await tester.tap(_change);
      await tester.pumpAndSettle();
      await tester.tap(find.text('/data/second'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('/data/first').last);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(200, 20));
      await tester.pumpAndSettle();

      expect(_sheet, findsNothing);
      expect(
        find.text('In /data/first, HD, Monitor second, no search yet'),
        findsOneWidget,
      );
      await tester.tap(_filled('Add to Films'));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(page['Films'].added.single.rootFolderId, 1);
      expect(page['Films'].added.single.qualityProfileId, 4);
      await page.stop(tester);
    },
  );

  testWidgets('a server that fails keeps the one tap and says what happened', (
    tester,
  ) async {
    final page = await _start(tester);
    await page.remember(tester, 'Films', _remembered);
    page['Films'].addFailure = const ServerError(statusCode: 500);
    await page.open(tester);

    await tester.tap(_filled('Add to Films'));
    await settle(tester);
    await tester.pumpAndSettle();

    expect(find.textContaining('Alien on Films: '), findsOneWidget);
    expect(find.text(_plan), findsOneWidget);
    expect(_filled('Add to Films'), findsOneWidget);
    expect(find.byType(AddScreen), findsOneWidget);
    expect(find.text('Open in Films'), findsNothing);
    await page.stop(tester);
  });

  testWidgets('more than one service to add to always opens the form', (
    tester,
  ) async {
    final page = await _start(tester, films: ['Films', 'Films 4K']);
    await page.remember(tester, 'Films', _remembered);
    await page.remember(tester, 'Films 4K', _remembered);
    await page.open(tester);

    expect(_plainAdd, findsOneWidget);
    expect(_change, findsNothing);
    expect(_filled('Add to Films'), findsNothing);
    expect(page['Films'].askedOptions, 0);
    expect(page['Films 4K'].askedOptions, 0);
    await tester.tap(_plainAdd);
    await tester.pumpAndSettle();
    expect(_sheet, findsOneWidget);
    expect(page['Films'].askedOptions, 1);

    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    expect(_plainAdd, findsOneWidget);
    expect(_change, findsNothing);
    expect(_filled('Add to Films'), findsNothing);
    expect(find.textContaining('In /data'), findsNothing);
    await page.stop(tester);
  });

  testWidgets('a service that offers no monitor choice opens the form', (
    tester,
  ) async {
    final page = await _start(tester, films: [], shows: ['Shows']);
    page['Shows'].monitors = false;
    await page.remember(tester, 'Shows', _rememberedSeries);
    await page.open(tester, candidate: page.candidate(kind: MediaKind.series));

    expect(_plainAdd, findsOneWidget);
    expect(_change, findsNothing);
    expect(_filled('Add to Shows'), findsNothing);
    await page.stop(tester);
  });

  testWidgets('a title the service already has offers Open, not Add', (
    tester,
  ) async {
    final page = await _start(tester);
    await page.remember(tester, 'Films', _remembered);
    page['Films'].held = 5;
    await page.open(tester, candidate: page.candidate(held: ['Films']));

    expect(find.text('Open in Films'), findsOneWidget);
    expect(find.text('Already added'), findsOneWidget);
    expect(_plainAdd, findsNothing);
    expect(_filled('Add to Films'), findsNothing);
    expect(_change, findsNothing);
    expect(page['Films'].askedOptions, 0);
    expect(page['Films'].found, 1);
    expect(page['Films'].added, isEmpty);
    await page.stop(tester);
  });

  testWidgets('a title the service has is never offered while it is checked', (
    tester,
  ) async {
    final page = await _start(tester);
    await page.remember(tester, 'Films', _remembered);
    page['Films'].held = 5;
    page['Films'].findGate = Completer<void>();
    await page.open(tester, candidate: page.candidate(held: ['Films']));

    expect(_plainAdd, findsNothing);
    expect(_filled('Add to Films'), findsNothing);
    expect(find.text('Open in Films'), findsOneWidget);

    page['Films'].findGate!.complete();
    await settle(tester);
    await tester.pumpAndSettle();
    expect(_plainAdd, findsNothing);
    expect(find.text('Open in Films'), findsOneWidget);
    await page.stop(tester);
  });

  testWidgets('a refusal says the server reason, stays and can be retried', (
    tester,
  ) async {
    final page = await _start(tester);
    await page.remember(tester, 'Films', _remembered);
    page['Films'].addFailure = const Validation(['Path is taken']);
    await page.open(tester);

    await tester.tap(_filled('Add to Films'));
    await settle(tester);
    await tester.pumpAndSettle();

    expect(find.textContaining('Path is taken'), findsOneWidget);
    expect(find.textContaining('Alien'), findsWidgets);
    expect(find.text('Added Alien to Films.'), findsNothing);
    expect(find.byType(AddScreen), findsOneWidget);
    expect(_sheet, findsNothing);
    expect(find.text('Open in Films'), findsNothing);
    expect(_filled('Add to Films'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(_filled('Add to Films')).onPressed,
      isNotNull,
    );
    expect(page['Films'].added, hasLength(1));

    page['Films'].addFailure = null;
    await tester.tap(_filled('Add to Films'));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(page['Films'].added, hasLength(2));
    expect(find.text('Open in Films'), findsOneWidget);
    await page.stop(tester);
  });

  testWidgets('without Seerr no cast, trailer or more like this is drawn', (
    tester,
  ) async {
    final page = await _start(tester);
    await page.remember(tester, 'Films', _remembered);
    await page.open(tester);

    expect(find.text('Cast'), findsNothing);
    expect(find.text('Trailer'), findsNothing);
    expect(find.text('More like this'), findsNothing);
    for (final slot in [CastAndTrailerSlot, MoreLikeThisSlot]) {
      expect(tester.getSize(find.byType(slot, skipOffstage: false)).height, 0);
    }
    final overview = tester.getBottomLeft(find.text(_overview)).dy;
    expect(
      tester
          .getTopLeft(find.byType(CastAndTrailerSlot, skipOffstage: false))
          .dy,
      overview,
    );
    expect(
      tester.getTopLeft(find.byType(MoreLikeThisSlot, skipOffstage: false)).dy,
      overview,
    );
    await page.stop(tester);
  });

  testWidgets(
    'with Seerr the page runs synopsis, trailer, cast, more like this '
    'above the Add button',
    (tester) async {
      final page = await _start(
        tester,
        withSeerr: true,
        size: const Size(400, 1800),
      );
      await page.remember(tester, 'Films', _remembered);
      await page.open(tester);

      final synopsis = tester.getTopLeft(find.text(_overview)).dy;
      final trailer = tester.getTopLeft(find.text('Trailer')).dy;
      final cast = tester.getTopLeft(find.text('Cast')).dy;
      final more = tester.getTopLeft(find.text('More like this')).dy;
      final add = tester.getTopLeft(_filled('Add to Films')).dy;
      expect(synopsis, lessThan(trailer));
      expect(trailer, lessThan(cast));
      expect(cast, lessThan(more));
      expect(more, lessThan(add));
      expect(find.text('Actor 1'), findsOneWidget);
      expect(page.seerr!.reads, hasLength(1));
      expect(page.seerr!.similarRefs, hasLength(1));
      await page.stop(tester);
    },
  );

  testWidgets('with third-party artwork off no picture is asked for', (
    tester,
  ) async {
    final page = await _start(
      tester,
      withSeerr: true,
      size: const Size(400, 1800),
    );
    await page.remember(tester, 'Films', _remembered);
    await page.open(
      tester,
      candidate: page.candidate(pictures: true),
      artworkOf: 'Films',
    );

    expect(find.byType(TitleHeader), findsOneWidget);
    expect(_networkPictures(tester), 0);
    await page.stop(tester);
  });

  testWidgets('with artwork on the backdrop and poster are real pictures', (
    tester,
  ) async {
    final page = await _start(tester, artwork: true);
    await page.remember(tester, 'Films', _remembered);
    await page.open(
      tester,
      candidate: page.candidate(pictures: true),
      artworkOf: 'Films',
    );

    expect(_networkPictures(tester), greaterThanOrEqualTo(2));
    await page.stop(tester);
  });

  testWidgets('the Change link and the buttons are at least 48 dp', (
    tester,
  ) async {
    final page = await _start(tester);
    await page.remember(tester, 'Films', _remembered);
    await page.open(tester);

    for (final finder in [_change, _filled('Add to Films')]) {
      final size = tester.getSize(finder);
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
    }
    await page.stop(tester);
  });

  testWidgets('the one-tap page passes the accessibility guidelines', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final page = await _start(tester, withSeerr: true);
    await page.remember(tester, 'Films', _remembered);
    await page.open(tester);

    await expectAccessibleThroughout(
      tester,
      scrollable: find.byType(Scrollable).first,
      bothThemes: false,
    );
    semantics.dispose();
    await page.stop(tester);
  });

  for (final (label, theme, black) in [
    ('dark', AppThemeMode.dark, false),
    ('true black', AppThemeMode.dark, true),
  ]) {
    testWidgets('the one-tap page passes the guidelines in $label', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final page = await _start(
        tester,
        withSeerr: true,
        theme: theme,
        trueBlack: black,
      );
      await page.remember(tester, 'Films', _remembered);
      await page.open(tester);

      await expectAccessibleThroughout(
        tester,
        scrollable: find.byType(Scrollable).first,
        bothThemes: false,
      );
      semantics.dispose();
      await page.stop(tester);
    });
  }

  testWidgets('the form fallback button is at least 48 dp', (tester) async {
    final page = await _start(tester);
    await page.open(tester);

    final size = tester.getSize(_plainAdd);
    expect(size.height, greaterThanOrEqualTo(48));
    expect(size.width, greaterThanOrEqualTo(48));
    await page.stop(tester);
  });

  for (final (label, theme, black) in [
    ('light', AppThemeMode.light, false),
    ('dark', AppThemeMode.dark, false),
    ('true black', AppThemeMode.dark, true),
  ]) {
    testWidgets('text from 100% to 300% fits at 320 dp, $label', (
      tester,
    ) async {
      final page = await _start(
        tester,
        withSeerr: true,
        size: const Size(320, 640),
        theme: theme,
        trueBlack: black,
      );
      await page.remember(tester, 'Films', _remembered);
      page.seerr!.shortNames = true;
      await page.open(tester);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pumpAndSettle();
        await _fitsThroughout(tester);
        final add = _filled('Add to Films');
        expect(add, findsOneWidget, reason: 'at $scale');
        await tester.ensureVisible(add);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tester.getRect(add).bottom, lessThanOrEqualTo(640));
      }
      await page.stop(tester);
    });
  }

  testWidgets('the form fallback and the held page fit at 300% text', (
    tester,
  ) async {
    final page = await _start(tester, size: const Size(320, 640));
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    await page.open(tester);
    await _fitsThroughout(tester);
    expect(_plainAdd, findsOneWidget);
    await page.stop(tester);
  });

  testWidgets('on a wide screen the page, the headings and the buttons share '
      'one left edge', (tester) async {
    final page = await _start(tester, size: const Size(1100, 800));
    await page.remember(tester, 'Films', _remembered);
    page['Films'].held = 5;
    await page.open(tester, candidate: page.candidate(held: ['Films']));

    final edge = (1100 - maxContentWidth) / 2;
    expect(tester.getTopLeft(find.text(_overview)).dx, edge);
    expect(tester.getTopLeft(find.byType(SectionHeading)).dx, edge);
    expect(
      tester
          .getTopLeft(find.widgetWithText(OutlinedButton, 'Open in Films'))
          .dx,
      edge,
    );
    await page.stop(tester);
  });

  testWidgets('on a wide screen the plan line starts on the page edge', (
    tester,
  ) async {
    final page = await _start(tester, size: const Size(1100, 800));
    await page.remember(tester, 'Films', _remembered);
    await page.open(tester);

    final edge = (1100 - maxContentWidth) / 2;
    expect(tester.getTopLeft(find.text(_plan)).dx, edge);
    expect(tester.getTopLeft(find.text(_overview)).dx, edge);
    await page.stop(tester);
  });

  testWidgets('the add button is a live region only while it is adding', (
    tester,
  ) async {
    final page = await _start(tester);
    await page.remember(tester, 'Films', _remembered);
    page['Films'].gate = Completer<void>();
    await page.open(tester);

    bool live(String label) => tester
        .widget<Semantics>(
          find
              .ancestor(of: _filled(label), matching: find.byType(Semantics))
              .first,
        )
        .properties
        .liveRegion!;
    expect(live('Add to Films'), isFalse);
    await tester.tap(_filled('Add to Films'));
    await tester.pump();
    expect(live('Adding to Films'), isTrue);

    page['Films'].gate!.complete();
    await settle(tester);
    await tester.pumpAndSettle();
    await page.stop(tester);
  });

  testWidgets('at 300% text on a small phone the bar leaves the page usable', (
    tester,
  ) async {
    final page = await _start(tester, size: const Size(320, 640));
    await page.remember(tester, 'Films', _remembered);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    await page.open(tester);

    expect(tester.getSize(find.byType(AddBar)).height, lessThanOrEqualTo(320));
    final list = tester.getRect(find.byType(Scrollable).first);
    expect(list.height, greaterThanOrEqualTo(200));
    await tester.scrollUntilVisible(
      find.text(_overview),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final overview = tester.getRect(find.text(_overview));
    expect(overview.top, greaterThanOrEqualTo(list.top));
    expect(overview.top, lessThan(list.bottom));
    await page.stop(tester);
  });

  testWidgets('right to left, the plan, Change and Add start on the right', (
    tester,
  ) async {
    final page = await _start(tester, rtl: true);
    await page.remember(tester, 'Films', _remembered);
    await page.open(tester);

    final margin = pageMargin(tester.element(find.byType(AddScreen)));
    final right = 400 - margin;
    expect(tester.getTopRight(find.text(_plan)).dx, right);
    expect(tester.getTopRight(_change).dx, right);
    expect(tester.getTopRight(_filled('Add to Films')).dx, right);
    expect(tester.getTopLeft(_filled('Add to Films')).dx, margin);
    expect(tester.getTopRight(find.text(_overview)).dx, right);
    await page.stop(tester);
  });

  testWidgets('back leaves the page without adding anything', (tester) async {
    final page = await _start(tester);
    await page.remember(tester, 'Films', _remembered);
    await page.open(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(AddScreen), findsNothing);
    expect(page['Films'].added, isEmpty);
    await page.stop(tester);
  });

  testWidgets('cancelling the form keeps the page and adds nothing', (
    tester,
  ) async {
    final page = await _start(tester);
    await page.remember(tester, 'Films', _remembered);
    await page.open(tester);

    await tester.tap(_change);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();

    expect(_sheet, findsNothing);
    expect(find.byType(AddScreen), findsOneWidget);
    expect(find.text(_plan), findsOneWidget);
    expect(_filled('Add to Films'), findsOneWidget);
    expect(page['Films'].added, isEmpty);
    await page.stop(tester);
  });

  testWidgets('options that cannot be read give the form with its retry', (
    tester,
  ) async {
    final page = await _start(tester);
    await page.remember(tester, 'Films', _remembered);
    page['Films'].optionsFailure = const Unreachable();
    await page.open(tester);

    expect(_plainAdd, findsOneWidget);
    expect(_filled('Add to Films'), findsNothing);
    expect(_change, findsNothing);
    await tester.tap(_plainAdd);
    await tester.pumpAndSettle();
    final retry = find.descendant(
      of: _sheet,
      matching: find.byType(OutlinedButton),
    );
    expect(retry, findsOneWidget);

    page['Films'].optionsFailure = null;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(_sheetFilled('Add to Films'), findsOneWidget);
    expect(page['Films'].added, isEmpty);
    await page.stop(tester);
  });

  testWidgets('while the options are being read a tap adds nothing', (
    tester,
  ) async {
    final page = await _start(tester);
    await page.remember(tester, 'Films', _remembered);
    page['Films'].optionsGate = Completer<void>();
    await page.open(tester);

    expect(_plainAdd, findsOneWidget);
    expect(_filled('Add to Films'), findsNothing);
    await tester.tap(_plainAdd);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(_sheet, findsOneWidget);
    expect(page['Films'].added, isEmpty);

    page['Films'].optionsGate!.complete();
    await settle(tester);
    await tester.pumpAndSettle();
    expect(page['Films'].added, isEmpty);
    expect(_sheetFilled('Add to Films'), findsOneWidget);
    await page.stop(tester);
  });

  testWidgets('a service that is switched off does not stop the one tap', (
    tester,
  ) async {
    final page = await _start(tester, disabledFilms: ['Films 4K']);
    await page.remember(tester, 'Films', _remembered);
    await page.open(tester);

    expect(_filled('Add to Films'), findsOneWidget);
    expect(find.text(_plan), findsOneWidget);
    await tester.tap(_filled('Add to Films'));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(page['Films'].added, hasLength(1));
    expect(page['Films 4K'].added, isEmpty);
    await page.stop(tester);
  });

  testWidgets('two services where one has the title offer the form', (
    tester,
  ) async {
    final page = await _start(tester, films: ['Films', 'Films 4K']);
    await page.remember(tester, 'Films', _remembered);
    await page.remember(tester, 'Films 4K', _remembered);
    page['Films'].held = 5;
    await page.open(tester, candidate: page.candidate(held: ['Films']));

    expect(find.text('Open in Films'), findsOneWidget);
    expect(_plainAdd, findsOneWidget);
    expect(_change, findsNothing);
    expect(_filled('Add to Films 4K'), findsNothing);
    await tester.tap(_plainAdd);
    await tester.pumpAndSettle();
    expect(_sheet, findsOneWidget);
    expect(page['Films 4K'].added, isEmpty);
    await page.stop(tester);
  });

  testWidgets('a remembered monitor the server dropped is said as replaced', (
    tester,
  ) async {
    final page = await _start(tester);
    await page.remember(
      tester,
      'Films',
      const AddChoices(
        rootFolderId: 2,
        qualityProfileId: 4,
        monitorOptionId: 'dropped',
        searchNow: true,
      ),
    );
    await page.open(tester);

    expect(
      find.text('In /data/second, HD, Monitor first, search now'),
      findsOneWidget,
    );
    await tester.tap(_filled('Add to Films'));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(page['Films'].added.single.monitorOptionId, 'first');
    await page.stop(tester);
  });

  testWidgets('the section heading is the shared one, not a raw title style', (
    tester,
  ) async {
    final page = await _start(tester);
    page['Films'].held = 5;
    await page.open(tester, candidate: page.candidate(held: ['Films']));

    final heading = find.ancestor(
      of: find.text('Already added'),
      matching: find.byType(SectionHeading),
    );
    expect(heading, findsOneWidget);
    final style = tester.widget<Text>(find.text('Already added')).style;
    final theme = Theme.of(tester.element(find.byType(AddScreen)));
    expect(style, isNot(theme.textTheme.titleMedium));
    await page.stop(tester);
  });
}

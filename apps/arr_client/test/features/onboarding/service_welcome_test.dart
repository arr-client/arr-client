library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/destinations.dart';
import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/app/navigation/router.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/home/service_mark.dart';
import 'package:arr_client/features/onboarding/service_choices.dart';
import 'package:arr_client/features/onboarding/service_welcome_data.dart';
import 'package:arr_client/features/onboarding/service_welcome_screen.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart';
import '../../text_fits.dart';
import '../home/support.dart' show ArtworkSpy;

const _key = 'zq-key-0123456789';

const _offers = {CapabilityKind.library};

final _libraries = <String, FakeLibrary>{};

final _seeds = <String, List<LibraryItem> Function(String id)>{};

final _setups = <String, void Function(FakeLibrary library)>{};

Series _show(
  String instance,
  int id,
  String title, {
  ItemState state = ItemState.downloaded,
  bool art = false,
  String? sortTitle,
}) => Series(
  ref: ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: id),
  title: title,
  sortTitle: sortTitle ?? title,
  monitored: true,
  state: state,
  images: art
      ? [
          MediaImage(
            type: MediaImageType.poster,
            remoteUrl: Uri.parse('https://images.invalid/$id.jpg'),
          ),
        ]
      : const [],
);

List<LibraryItem> Function(String id) _plain(int count, {int onTheWay = 0}) =>
    (id) => [
      for (var i = 1; i <= count; i++)
        _show(
          id,
          i,
          'Show ${i.toString().padLeft(2, '0')}',
          state: i <= onTheWay ? ItemState.downloading : ItemState.downloaded,
        ),
    ];

List<LibraryItem> Function(String id) _mixed() =>
    (id) => [
      for (var i = 14; i >= 11; i--) _show(id, i, 'Zulu $i', art: true),
      for (var i = 10; i >= 1; i--)
        _show(id, i, 'Alpha ${i.toString().padLeft(2, '0')}'),
    ];

class _ShowsModule extends FakeModule {
  _ShowsModule({super.offers = _offers})
    : super(
        'shows',
        itemKind: MediaKind.series,
        category: ModuleCategory.series,
        library: (context) => _libraries.putIfAbsent(context.instance.id, () {
          final make = _seeds[context.instance.name];
          final library =
              FakeLibrary(
                  itemKind: MediaKind.series,
                  items: make == null
                      ? <LibraryItem>[]
                      : make(context.instance.id),
                )
                ..route = (ref) => ModuleRoute(
                  instanceId: ref.instanceId,
                  path: 'shows/items/${ref.remoteId}',
                );
          _setups[context.instance.name]?.call(library);
          return library;
        }),
      );

  @override
  ModuleDescriptor get descriptor => const ModuleDescriptor(
    displayName: 'Shows',
    icon: Icons.tv,
    category: ModuleCategory.series,
    authKinds: [AuthKind.apiKey],
    apiKeyHeader: ApiKeyHeader('X-Api-Key'),
    defaultPort: 8989,
    minimumVersion: '1',
    testedVersion: '1',
  );
}

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

ImageProvider<Object> _unwrapped(ImageProvider<Object> image) {
  var current = image;
  while (current is ResizeImage) {
    current = current.imageProvider;
  }
  return current;
}

bool _fetched(ImageProvider<Object> image) =>
    image is! MemoryImage && image is! AssetImage;

int _imageRequests(WidgetTester tester) {
  var found = 0;
  void visit(Element element) {
    final widget = element.widget;
    if (widget is Image && _fetched(_unwrapped(widget.image))) found++;
    if (widget is FadeInImage && _fetched(_unwrapped(widget.image))) found++;
    if (widget is DecoratedBox) {
      final image = widget.decoration is BoxDecoration
          ? (widget.decoration as BoxDecoration).image
          : null;
      if (image != null && _fetched(_unwrapped(image.image))) found++;
    }
    element.visitChildren(visit);
  }

  tester.binding.rootElement!.visitChildren(visit);
  return found;
}

class _Rig {
  _Rig(this.app, this.router, this.module);

  final TestApp app;

  final GoRouter router;

  final _ShowsModule module;

  String get path => router.routeInformationProvider.value.uri.path;

  Future<void> stop(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 11));
    await app.stop(tester);
  }
}

Future<_Rig> _open(
  WidgetTester tester, {
  Set<CapabilityKind> offers = _offers,
  Size size = const Size(400, 800),
  double textScale = 1,
  bool dark = false,
  bool trueBlack = false,
  bool artwork = true,
  bool rtl = false,
  List<Override> overrides = const [],
  List<String> existing = const [],
  String? location,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (dark) {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  }
  final module = _ShowsModule(offers: offers);
  final app = await TestApp.start(tester, modules: [module]);
  if (!artwork) {
    await app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  for (final name in existing) {
    await app.add(module, name);
  }
  final router = createRouter(app.services.modules);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appServicesProvider.overrideWithValue(app.services),
        ...overrides,
      ],
      retry: (_, _) => null,
      child: MaterialApp.router(
        theme: ArrTheme.light(),
        darkTheme: ArrTheme.dark(trueBlack: trueBlack),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
        routerConfig: router,
      ),
    ),
  );
  await settle(tester);
  await tester.pumpAndSettle();
  if (location != null) {
    router.go(location);
    await tester.pumpAndSettle();
  }
  return _Rig(app, router, module);
}

Future<String> _idOf(_Rig rig, String name) async {
  final instances = await rig.app.services.profiles.instances(
    await rig.app.activeProfile,
  );
  return instances.firstWhere((instance) => instance.name == name).id;
}

Future<_Rig> _openWelcome(
  WidgetTester tester, {
  String name = 'Den TV',
  Set<CapabilityKind> offers = _offers,
  Size size = const Size(400, 900),
  double textScale = 1,
  bool dark = false,
  bool trueBlack = false,
  bool artwork = true,
  bool rtl = false,
  List<Override> overrides = const [],
}) async {
  final rig = await _open(
    tester,
    offers: offers,
    size: size,
    textScale: textScale,
    dark: dark,
    trueBlack: trueBlack,
    artwork: artwork,
    rtl: rtl,
    overrides: overrides,
    existing: [name],
  );
  final id = await _idOf(rig, name);
  rig.router.go(serviceWelcomeLocation(id));
  await tester.pumpAndSettle();
  return rig;
}

Finder _field(String name) => find.byKey(ValueKey(name));

Finder _button(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);

Future<void> _press(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String name, String text) async {
  await tester.ensureVisible(_field(name));
  await tester.enterText(_field(name), text);
  await tester.pump();
}

Future<void> _fillAndAdd(WidgetTester tester, {String? name}) async {
  await _enter(tester, 'address', '192.168.1.10:8989');
  await _enter(tester, 'apiKey', _key);
  if (name != null) await _enter(tester, 'name', name);
  await _press(tester, _button('Test connection'));
  await _press(tester, _button('Add service'));
}

Future<void> _chooseShows(WidgetTester tester) => _press(
  tester,
  find.descendant(
    of: find.widgetWithText(ServiceChoiceCard, 'Shows'),
    matching: find.text('Shows'),
  ),
);

Finder _welcome() => find.byType(ServiceWelcomeScreen);

Finder _cards() => find.descendant(
  of: _welcome(),
  matching: find.byType(PosterCard, skipOffstage: false),
);

List<String> _titles(WidgetTester tester) => [
  for (final card in tester.widgetList<PosterCard>(_cards())) card.title,
];

List<String> _spoken(WidgetTester tester) {
  final labels = <String>[];
  void visit(SemanticsNode node) {
    if (node.label.trim().isNotEmpty) labels.add(node.label);
    for (final child in node.debugListChildrenInOrder(
      DebugSemanticsDumpOrder.traversalOrder,
    )) {
      visit(child);
    }
  }

  for (final view in tester.binding.renderViews) {
    final root = view.owner!.semanticsOwner!.rootSemanticsNode;
    if (root != null) visit(root);
  }
  return labels;
}

int _at(List<String> spoken, String part) =>
    spoken.indexWhere((label) => label.contains(part));

void _expectNotCut(Finder text) {
  for (final element in text.evaluate()) {
    final paragraph = element.renderObject;
    if (paragraph is! RenderParagraph) continue;
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: '"${paragraph.text.toPlainText()}" is cut off by a line limit',
    );
  }
}

void main() {
  setUp(() {
    _libraries.clear();
    _seeds.clear();
    _setups.clear();
  });

  group('what is read', () {
    test('shows at most twelve posters, those with artwork first', () {
      final posters = welcomePosters(_mixed()('a'));
      expect(posters, hasLength(12));
      expect(
        [for (final item in posters.take(4)) item.title],
        ['Zulu 11', 'Zulu 12', 'Zulu 13', 'Zulu 14'],
      );
      expect(posters.last.title, 'Alpha 08');
    });

    test('posters follow the sort title without regard to case, not the '
        'order they arrive in', () {
      final items = [
        _show('a', 1, 'alpha', sortTitle: 'Banana'),
        _show('a', 2, 'Zed', sortTitle: 'apple'),
        _show('a', 3, 'Mango', sortTitle: 'cherry'),
      ];
      expect(
        [for (final item in welcomePosters(items)) item.title],
        ['Zed', 'alpha', 'Mango'],
      );
    });

    test('artwork first keeps the sort title order inside each group', () {
      final items = [
        _show('a', 1, 'plain one', sortTitle: 'Delta'),
        _show('a', 2, 'art one', sortTitle: 'echo', art: true),
        _show('a', 3, 'plain two', sortTitle: 'alpha'),
        _show('a', 4, 'art two', sortTitle: 'Bravo', art: true),
      ];
      expect(
        [for (final item in welcomePosters(items)) item.title],
        ['art two', 'art one', 'plain two', 'plain one'],
      );
    });

    test(
      'a service not yet in the profile or not yet answering is reading',
      () {
        expect(
          welcomeRead(scoped: false, kind: MediaKind.series, found: true),
          isA<WelcomeReading>(),
        );
        expect(
          welcomeRead(scoped: true, kind: MediaKind.series, found: false),
          isA<WelcomeReading>(),
        );
      },
    );

    test('a service with no library has nothing to read', () {
      expect(
        welcomeRead(scoped: true, kind: null, found: false),
        isA<WelcomeNoLibrary>(),
      );
    });

    test('a read that is not finished claims no count, saved or not', () {
      final items = _plain(3)('a');
      expect(
        welcomeRead(
          scoped: true,
          kind: MediaKind.series,
          found: true,
          isLoading: true,
          items: items,
        ),
        isA<WelcomeReading>(),
      );
      expect(
        welcomeRead(scoped: true, kind: MediaKind.series, found: true),
        isA<WelcomeReading>(),
      );
    });

    test('a failed read says so and claims no count, saved or not', () {
      final read = welcomeRead(
        scoped: true,
        kind: MediaKind.series,
        found: true,
        failure: const Unreachable(),
        items: _plain(3)('a'),
      );
      expect(read, isA<WelcomeFailed>());
      expect((read as WelcomeFailed).failure, isA<Unreachable>());
    });

    test('a finished read counts the items and those on the way', () {
      final read = welcomeRead(
        scoped: true,
        kind: MediaKind.series,
        found: true,
        items: _plain(5, onTheWay: 2)('a'),
      );
      expect(read, isA<WelcomeLibrary>());
      final library = read as WelcomeLibrary;
      expect(library.count, 5);
      expect(library.onTheWay, 2);
      expect(library.kind, MediaKind.series);
    });

    test('a finished read of nothing counts zero', () {
      final read = welcomeRead(
        scoped: true,
        kind: MediaKind.series,
        found: true,
        items: const [],
      );
      expect((read as WelcomeLibrary).count, 0);
      expect(read.posters, isEmpty);
    });

    test('each kind is counted in its own words', () {
      final strings = lookupAppLocalizations(const Locale('en'));
      expect(welcomeHeld(strings, MediaKind.series, 412), '412 series');
      expect(welcomeHeld(strings, MediaKind.series, 1), '1 series');
      expect(welcomeHeld(strings, MediaKind.movie, 1204), '1,204 movies');
      expect(welcomeHeld(strings, MediaKind.movie, 1), '1 movie');
      expect(welcomeHeld(strings, MediaKind.artist, 2), '2 artists');
      expect(welcomeHeld(strings, MediaKind.artist, 1), '1 artist');
      expect(welcomeHeld(strings, MediaKind.author, 3), '3 authors');
      expect(welcomeHeld(strings, MediaKind.author, 1), '1 author');
      expect(welcomeHeld(strings, MediaKind.book, 4), '4 books');
      expect(welcomeHeld(strings, MediaKind.book, 1), '1 book');
      expect(welcomeHeld(strings, MediaKind.album, 5), '5 items');
      expect(welcomeHeld(strings, MediaKind.album, 1), '1 item');
    });

    test('what is on the way is named only when there is some', () {
      final strings = lookupAppLocalizations(const Locale('en'));
      WelcomeLibrary library(int onTheWay) => WelcomeLibrary(
        kind: MediaKind.series,
        count: 412,
        onTheWay: onTheWay,
        posters: const [],
      );
      expect(welcomeCounts(strings, library(38)), '412 series, 38 on the way');
      expect(welcomeCounts(strings, library(0)), '412 series');
    });

    test('only artists and albums are shown square', () {
      expect(welcomeSquare(MediaKind.artist), isTrue);
      expect(welcomeSquare(MediaKind.album), isTrue);
      expect(welcomeSquare(MediaKind.series), isFalse);
      expect(welcomeSquare(MediaKind.movie), isFalse);
      expect(welcomeSquare(MediaKind.author), isFalse);
    });
  });

  group('after a first service is added', () {
    testWidgets('the welcome shows the name, the counts and the posters', (
      tester,
    ) async {
      _seeds['Shows'] = _mixed();
      final rig = await _open(tester, size: const Size(4000, 900));

      expect(find.text('Welcome'), findsOneWidget);
      await _chooseShows(tester);
      await _fillAndAdd(tester);

      expect(_welcome(), findsOneWidget);
      expect(
        find.descendant(of: _welcome(), matching: find.text('Shows')),
        findsOneWidget,
      );
      expect(find.text('14 series'), findsOneWidget);
      expect(_titles(tester), hasLength(12));
      expect(_button('Open Home'), findsOneWidget);
      expect(_button('Discover something new'), findsOneWidget);
      await rig.stop(tester);
    });

    testWidgets('counts what is on the way in the same line', (tester) async {
      _seeds['Shows'] = _plain(7, onTheWay: 3);
      final rig = await _open(tester);

      await _chooseShows(tester);
      await _fillAndAdd(tester);

      expect(find.text('7 series, 3 on the way'), findsOneWidget);
      await rig.stop(tester);
    });

    testWidgets('one series is counted in the singular', (tester) async {
      _seeds['Shows'] = _plain(1);
      final rig = await _open(tester);

      await _chooseShows(tester);
      await _fillAndAdd(tester);

      expect(find.text('1 series'), findsOneWidget);
      await rig.stop(tester);
    });

    testWidgets('Open Home goes to Home and the welcome is gone', (
      tester,
    ) async {
      _seeds['Shows'] = _plain(3);
      final rig = await _open(tester);
      await _chooseShows(tester);
      await _fillAndAdd(tester);

      await _press(tester, _button('Open Home'));

      expect(_welcome(), findsNothing);
      expect(rig.path, '/');
      expect(find.text('Welcome'), findsNothing);
      await rig.stop(tester);
    });

    testWidgets('back leaves the welcome and the form for where the person '
        'came from', (tester) async {
      _seeds['Shows'] = _plain(3);
      final rig = await _open(tester);
      await _chooseShows(tester);
      await _fillAndAdd(tester);
      expect(_welcome(), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(_welcome(), findsNothing);
      expect(find.text('Add service'), findsNothing);
      expect(rig.path, '/');
      await rig.stop(tester);
    });

    testWidgets('a service saved without a test has no library to count and '
        'still opens Home', (tester) async {
      final rig = await _open(tester);
      rig.module.failure = const Unreachable();
      await _chooseShows(tester);
      await _enter(tester, 'address', '192.168.1.10:8989');
      await _enter(tester, 'apiKey', _key);
      await _press(tester, _button('Test connection'));
      await _press(tester, _button('Save anyway'));

      expect(_welcome(), findsOneWidget);
      expect(
        find.text(
          'There is no library to count for this service. Home shows what '
          'it offers.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('series'), findsNothing);
      await _press(tester, _button('Open Home'));
      expect(rig.path, '/');
      await rig.stop(tester);
    });
  });

  group('when it is not shown', () {
    testWidgets('saving an edit goes back with no welcome', (tester) async {
      _seeds['Den TV'] = _plain(3);
      final rig = await _open(tester, existing: ['Den TV']);
      final id = await _idOf(rig, 'Den TV');

      unawaited(rig.router.push<void>(editInstanceLocation(id)));
      await tester.pumpAndSettle();
      await _enter(tester, 'name', 'Den TV 2');
      await _press(tester, _button('Test connection'));
      await _press(tester, _button('Save'));

      expect(_welcome(), findsNothing);
      expect(find.textContaining('series'), findsNothing);
      expect(rig.path, '/');
      await rig.stop(tester);
    });

    testWidgets('it does not come back after Home, a profile switch or a '
        'new visit to the services', (tester) async {
      _seeds['Shows'] = _plain(3);
      final rig = await _open(tester);
      await _chooseShows(tester);
      await _fillAndAdd(tester);
      await _press(tester, _button('Open Home'));

      final other = await rig.app.addProfile('Other');
      final first = await rig.app.activeProfile;
      await rig.app.services.preferences.setActiveProfile(other);
      await tester.pumpAndSettle();
      await rig.app.services.preferences.setActiveProfile(first);
      await tester.pumpAndSettle();
      rig.router.go(moreLocation(MoreEntry.services));
      await tester.pumpAndSettle();

      expect(_welcome(), findsNothing);
      await rig.stop(tester);
    });
  });

  group('a second service of the same kind', () {
    testWidgets('shows the welcome for the new one only, with its own counts', (
      tester,
    ) async {
      _seeds['Den TV'] = _plain(3);
      _seeds['Attic TV'] = _plain(9, onTheWay: 1);
      final rig = await _open(
        tester,
        existing: ['Den TV'],
        size: const Size(3000, 900),
      );

      unawaited(rig.router.push<void>(addInstanceLocation));
      await tester.pumpAndSettle();
      await _chooseShows(tester);
      await _fillAndAdd(tester, name: 'Attic TV');

      expect(_welcome(), findsOneWidget);
      expect(
        find.descendant(of: _welcome(), matching: find.text('Attic TV')),
        findsOneWidget,
      );
      expect(find.text('9 series, 1 on the way'), findsOneWidget);
      expect(find.textContaining('12 series'), findsNothing);
      expect(find.text('3 series'), findsNothing);
      expect(_titles(tester), hasLength(9));

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(_welcome(), findsNothing);
      expect(find.text('Add service'), findsNothing);
      expect(rig.path, '/');
      await rig.stop(tester);
    });
  });

  group('another service of the same kind', () {
    testWidgets('that failed to read does not touch the new one counts or '
        'posters', (tester) async {
      _seeds['Den TV'] = _plain(5);
      _setups['Den TV'] = (library) => library.failure = const Unreachable();
      _seeds['Attic TV'] = _plain(9, onTheWay: 2);
      final rig = await _open(
        tester,
        existing: ['Den TV'],
        size: const Size(3000, 900),
      );

      unawaited(rig.router.push<void>(addInstanceLocation));
      await tester.pumpAndSettle();
      await _chooseShows(tester);
      await _fillAndAdd(tester, name: 'Attic TV');

      expect(_welcome(), findsOneWidget);
      expect(find.text('9 series, 2 on the way'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
      expect(find.textContaining('could not be read'), findsNothing);
      final attic = await _idOf(rig, 'Attic TV');
      final keys = [
        for (final card in tester.widgetList<PosterCard>(_cards()))
          (card.key! as ValueKey<(String, ItemRef)>).value.$2.instanceId,
      ];
      expect(keys, hasLength(9));
      expect(keys.toSet(), {attic});
      await rig.stop(tester);
    });

    testWidgets('that is still reading does not make the new one read', (
      tester,
    ) async {
      _seeds['Den TV'] = _plain(5);
      final gate = Completer<void>();
      _setups['Den TV'] = (library) => library.gate = gate;
      _seeds['Attic TV'] = _plain(4);
      final rig = await _open(
        tester,
        existing: ['Den TV'],
        size: const Size(2000, 900),
      );

      unawaited(rig.router.push<void>(addInstanceLocation));
      await tester.pumpAndSettle();
      await _chooseShows(tester);
      await _fillAndAdd(tester, name: 'Attic TV');

      expect(find.text('4 series'), findsOneWidget);
      expect(_titles(tester), hasLength(4));
      gate.complete();
      await rig.stop(tester);
    });
  });

  group('every way in', () {
    testWidgets('the Settings services list Add service shows the welcome', (
      tester,
    ) async {
      _seeds['Attic TV'] = _plain(6);
      final rig = await _open(tester, existing: ['Den TV']);
      rig.router.go(moreLocation(MoreEntry.services));
      await tester.pumpAndSettle();

      await _press(tester, find.text('Add service'));
      await _chooseShows(tester);
      await _fillAndAdd(tester, name: 'Attic TV');

      expect(_welcome(), findsOneWidget);
      expect(find.text('6 series'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(_welcome(), findsNothing);
      expect(find.text('Add service'), findsOneWidget);
      expect(rig.path, moreLocation(MoreEntry.services));
      await rig.stop(tester);
    });

    testWidgets('the service picker shows the welcome', (tester) async {
      _seeds['Shows'] = _plain(2);
      final rig = await _open(tester);
      unawaited(rig.router.push<void>(addInstanceLocation));
      await tester.pumpAndSettle();
      await _chooseShows(tester);
      await _fillAndAdd(tester);

      expect(_welcome(), findsOneWidget);
      expect(find.text('2 series'), findsOneWidget);
      await rig.stop(tester);
    });

    testWidgets('the empty Home shows the welcome', (tester) async {
      _seeds['Shows'] = _plain(2);
      final rig = await _open(tester);
      await _chooseShows(tester);
      await _fillAndAdd(tester);

      expect(_welcome(), findsOneWidget);
      expect(find.text('2 series'), findsOneWidget);
      await rig.stop(tester);
    });
  });

  group('reading', () {
    testWidgets('while it reads there is a skeleton and no count', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final gate = Completer<void>();
      _seeds['Den TV'] = _plain(4);
      _setups['Den TV'] = (library) => library
        ..cached = Cached(library.items, fetchedAt: DateTime(2026, 12, 27))
        ..gate = gate;
      final rig = await _open(tester, existing: ['Den TV']);
      final id = await _idOf(rig, 'Den TV');

      rig.router.go(serviceWelcomeLocation(id));
      await tester.pumpAndSettle();

      expect(_welcome(), findsOneWidget);
      expect(find.textContaining('series'), findsNothing);
      expect(find.textContaining('Nothing in this library'), findsNothing);
      expect(find.textContaining('0'), findsNothing);
      expect(_cards(), findsNothing);
      expect(find.bySemanticsLabel('Reading the library'), findsOneWidget);
      expect(_button('Open Home'), findsOneWidget);
      await _press(tester, _button('Open Home'));
      expect(rig.path, '/');

      gate.complete();
      await tester.pumpAndSettle();
      semantics.dispose();
      await rig.stop(tester);
    });

    for (final width in [360.0, 600.0]) {
      for (final rtl in [false, true]) {
        testWidgets('the skeleton rail starts at the page edge, 24 dp under '
            'the button, at ${width.round()} dp '
            '${rtl ? 'right to left' : 'left to right'}', (tester) async {
          final gate = Completer<void>();
          _seeds['Den TV'] = _plain(4);
          _setups['Den TV'] = (library) => library.gate = gate;
          final rig = await _open(
            tester,
            existing: ['Den TV'],
            size: Size(width, 900),
            rtl: rtl,
          );
          final id = await _idOf(rig, 'Den TV');
          rig.router.go(serviceWelcomeLocation(id));
          await tester.pumpAndSettle();

          final skeleton = find.byWidgetPredicate(
            (widget) => widget.runtimeType.toString() == '_SkeletonRail',
          );
          final rail = tester.getRect(skeleton);
          final box = tester.getRect(
            find
                .descendant(of: skeleton, matching: find.byType(DecoratedBox))
                .first,
          );
          final margin = width < 600 ? 16.0 : 24.0;
          if (rtl) {
            expect(width - box.right, margin);
          } else {
            expect(box.left, margin);
          }
          expect(box.top - rail.top, 24);
          gate.complete();
          await tester.pumpAndSettle();
          await rig.stop(tester);
        });
      }
    }

    testWidgets('the counts arrive when the read ends', (tester) async {
      final gate = Completer<void>();
      _seeds['Den TV'] = _plain(4);
      _setups['Den TV'] = (library) => library.gate = gate;
      final rig = await _open(tester, existing: ['Den TV']);
      final id = await _idOf(rig, 'Den TV');

      rig.router.go(serviceWelcomeLocation(id));
      await tester.pumpAndSettle();
      expect(find.text('4 series'), findsNothing);
      gate.complete();
      await tester.pumpAndSettle();

      expect(find.text('4 series'), findsOneWidget);
      expect(_titles(tester), hasLength(4));
      await rig.stop(tester);
    });

    testWidgets('an empty library says so and claims no count', (tester) async {
      final rig = await _openWelcome(tester);

      expect(
        find.text(
          'Nothing in this library yet. What you add will show up here.',
        ),
        findsOneWidget,
      );
      expect(find.text('0 series'), findsNothing);
      expect(_cards(), findsNothing);
      expect(_button('Open Home'), findsOneWidget);
      await rig.stop(tester);
    });

    testWidgets('a failed read says so with Retry, claims no count, and Open '
        'Home still works', (tester) async {
      _seeds['Den TV'] = _plain(4);
      _setups['Den TV'] = (library) => library.failure = const Unreachable();
      final rig = await _open(tester, existing: ['Den TV']);
      final id = await _idOf(rig, 'Den TV');

      rig.router.go(serviceWelcomeLocation(id));
      await tester.pumpAndSettle();
      final library = _libraries[id]!;

      expect(
        find.textContaining('The library could not be read'),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);
      expect(find.textContaining('series'), findsNothing);
      expect(find.textContaining('Nothing in this library'), findsNothing);
      expect(_cards(), findsNothing);
      expect(find.byType(PosterRail), findsNothing);

      library.failure = null;
      await _press(tester, find.text('Retry'));

      expect(find.text('Retry'), findsNothing);
      expect(find.text('4 series'), findsOneWidget);
      expect(_titles(tester), hasLength(4));
      await rig.stop(tester);
    });

    testWidgets('Open Home works while the read has failed', (tester) async {
      _seeds['Den TV'] = _plain(4);
      _setups['Den TV'] = (library) => library.failure = const Unreachable();
      final rig = await _open(tester, existing: ['Den TV']);
      final id = await _idOf(rig, 'Den TV');

      rig.router.go(serviceWelcomeLocation(id));
      await tester.pumpAndSettle();
      await _press(tester, _button('Open Home'));

      expect(_welcome(), findsNothing);
      expect(rig.path, '/');
      await rig.stop(tester);
    });

    testWidgets('a service with no library gives Open Home and no count', (
      tester,
    ) async {
      final rig = await _openWelcome(
        tester,
        offers: const {CapabilityKind.calendar},
      );

      expect(
        find.text(
          'There is no library to count for this service. Home shows what '
          'it offers.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('series'), findsNothing);
      expect(_button('Open Home'), findsOneWidget);
      await rig.stop(tester);
    });
  });

  group('where it leads', () {
    testWidgets('Discover something new shows when Discover is offered and '
        'opens it', (tester) async {
      final rig = await _openWelcome(
        tester,
        offers: const {CapabilityKind.library, CapabilityKind.discovery},
      );

      expect(_button('Discover something new'), findsOneWidget);
      await _press(tester, _button('Discover something new'));

      expect(_welcome(), findsNothing);
      expect(rig.path, '/discover');
      await rig.stop(tester);
    });

    testWidgets('no Discover button when Discover is not offered', (
      tester,
    ) async {
      final rig = await _openWelcome(
        tester,
        offers: const {CapabilityKind.calendar},
      );

      expect(_button('Open Home'), findsOneWidget);
      expect(_button('Discover something new'), findsNothing);
      expect(find.textContaining('Discover'), findsNothing);
      await rig.stop(tester);
    });

    testWidgets('a poster opens its page and back returns to the welcome', (
      tester,
    ) async {
      _seeds['Den TV'] = _plain(3);
      final rig = await _open(tester, existing: ['Den TV']);
      final id = await _idOf(rig, 'Den TV');
      rig.router.go(serviceWelcomeLocation(id));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(PosterCard, 'Show 02').first);
      await tester.pumpAndSettle();

      expect(find.textContaining('item 2'), findsOneWidget);
      expect(_welcome(), findsNothing);
      rig.router.pop();
      await tester.pumpAndSettle();
      expect(_welcome(), findsOneWidget);
      expect(find.text('3 series'), findsOneWidget);
      await rig.stop(tester);
    });
  });

  group('the posters', () {
    testWidgets('twelve at most, the ones with artwork first', (tester) async {
      _seeds['Den TV'] = _mixed();
      final rig = await _open(
        tester,
        existing: ['Den TV'],
        size: const Size(4000, 900),
      );
      final id = await _idOf(rig, 'Den TV');
      rig.router.go(serviceWelcomeLocation(id));
      await tester.pumpAndSettle();

      expect(tester.widget<PosterRail>(find.byType(PosterRail)).itemCount, 12);
      final titles = _titles(tester);
      expect(titles, hasLength(12));
      expect(titles.take(4), ['Zulu 11', 'Zulu 12', 'Zulu 13', 'Zulu 14']);
      expect(titles.skip(4), [
        for (var i = 1; i <= 8; i++) 'Alpha ${i.toString().padLeft(2, '0')}',
      ]);
      expect(find.text('14 series'), findsOneWidget);
      await rig.stop(tester);
    });

    testWidgets('with artwork on the posters are asked for', (tester) async {
      _seeds['Den TV'] = _mixed();
      final spy = ArtworkSpy();
      final rig = await _open(
        tester,
        existing: ['Den TV'],
        size: const Size(2000, 900),
        overrides: [spy.override],
      );
      final id = await _idOf(rig, 'Den TV');
      rig.router.go(serviceWelcomeLocation(id));
      await tester.pumpAndSettle();

      expect(spy.served, contains(Uri.parse('https://images.invalid/11.jpg')));
      expect(_imageRequests(tester), greaterThan(0));
      await rig.stop(tester);
    });

    testWidgets('with artwork off nothing is asked for or built as a network '
        'image', (tester) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      _seeds['Den TV'] = _mixed();
      final spy = ArtworkSpy();
      final rig = await _open(
        tester,
        existing: ['Den TV'],
        size: const Size(4000, 900),
        artwork: false,
        overrides: [spy.override],
      );
      final id = await _idOf(rig, 'Den TV');
      rig.router.go(serviceWelcomeLocation(id));
      await tester.pumpAndSettle();

      expect(_titles(tester), hasLength(12));
      expect(spy.served, isEmpty);
      expect(counter.clients, 0);
      expect(_imageRequests(tester), 0);
      expect(find.byType(Image, skipOffstage: false), findsNothing);
      expect(find.byType(FadeInImage, skipOffstage: false), findsNothing);
      expect(
        find.descendant(
          of: _welcome(),
          matching: find.byType(ArtworkPlaceholder),
        ),
        findsWidgets,
      );
      await rig.stop(tester);
    });
  });

  group('for everyone', () {
    for (final width in [360.0, 599.0, 600.0, 839.0, 840.0, 1200.0]) {
      final margin = width < 600
          ? 16.0
          : (width <= 888 ? 24.0 : (width - 840) / 2);
      testWidgets('the counts, the button and the first poster share the '
          'page edge at ${width.round()} dp', (tester) async {
        _seeds['Den TV'] = _plain(4);
        final rig = await _openWelcome(tester, size: Size(width, 900));

        final poster = tester.getRect(_cards().first).left;
        final counts = tester.getTopLeft(find.text('4 series')).dx;
        final open = tester.getTopLeft(_button('Open Home')).dx;
        expect(poster, margin);
        expect(counts, margin);
        expect(open, margin);
        await rig.stop(tester);
      });

      testWidgets('the same edge on the right in right to left at '
          '${width.round()} dp', (tester) async {
        _seeds['Den TV'] = _plain(4);
        final rig = await _openWelcome(
          tester,
          size: Size(width, 900),
          rtl: true,
        );

        final poster = tester.getRect(_cards().first).right;
        final counts = tester.getRect(find.text('4 series')).right;
        expect(poster, width - margin);
        expect(counts, width - margin);
        await rig.stop(tester);
      });
    }

    testWidgets('the buttons and Retry are at least 48 dp, drawn and tapped', (
      tester,
    ) async {
      final rig = await _openWelcome(
        tester,
        offers: const {CapabilityKind.library, CapabilityKind.discovery},
        size: const Size(320, 640),
      );

      for (final label in ['Open Home', 'Discover something new']) {
        final button = _button(label);
        expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(button).width, greaterThanOrEqualTo(48));
        final ink = find.descendant(of: button, matching: find.byType(InkWell));
        expect(tester.getSize(ink).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(ink).width, greaterThanOrEqualTo(48));
      }
      await rig.stop(tester);
    });

    testWidgets('Retry is at least 48 dp at 320 dp', (tester) async {
      _seeds['Den TV'] = _plain(2);
      _setups['Den TV'] = (library) => library.failure = const Unreachable();
      final rig = await _open(
        tester,
        existing: ['Den TV'],
        size: const Size(320, 640),
      );
      final id = await _idOf(rig, 'Den TV');
      rig.router.go(serviceWelcomeLocation(id));
      await tester.pumpAndSettle();

      final retry = find.widgetWithText(TextButton, 'Retry');
      expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(retry).width, greaterThanOrEqualTo(48));
      final ink = find.descendant(of: retry, matching: find.byType(InkWell));
      expect(tester.getSize(ink).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(ink).width, greaterThanOrEqualTo(48));
      await rig.stop(tester);
    });

    for (final (theme, dark, black) in [
      ('light', false, false),
      ('dark', true, false),
      ('true black', true, true),
    ]) {
      testWidgets('fits at 320 dp from 1x to 3x text in $theme', (
        tester,
      ) async {
        for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
          _libraries.clear();
          _seeds['A Very Long Family Room Television Name'] = _mixed();
          final rig = await _openWelcome(
            tester,
            name: 'A Very Long Family Room Television Name',
            offers: const {CapabilityKind.library, CapabilityKind.discovery},
            size: const Size(320, 640),
            textScale: scale,
            dark: dark,
            trueBlack: black,
          );

          expect(tester.takeException(), isNull, reason: '$scale in $theme');
          final texts = find.descendant(
            of: _welcome(),
            matching: find.byType(RichText),
          );
          expectTextFits(texts);
          _expectNotCut(texts);
          expect(_button('Open Home'), findsOneWidget);
          expect(_button('Discover something new'), findsOneWidget);
          await rig.stop(tester);
        }
      });
    }

    for (final (theme, dark, black) in [
      ('light', false, false),
      ('dark', true, false),
      ('true black', true, true),
    ]) {
      testWidgets('a failed read with Retry fits at 320 dp from 1x to 3x text '
          'in $theme and Retry stays 48 dp', (tester) async {
        for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
          _libraries.clear();
          _seeds['A Very Long Family Room Television Name'] = _plain(2);
          _setups['A Very Long Family Room Television Name'] = (library) =>
              library.failure = const Unreachable();
          final rig = await _openWelcome(
            tester,
            name: 'A Very Long Family Room Television Name',
            offers: const {CapabilityKind.library, CapabilityKind.discovery},
            size: const Size(320, 640),
            textScale: scale,
            dark: dark,
            trueBlack: black,
          );

          expect(tester.takeException(), isNull, reason: '$scale in $theme');
          final texts = find.descendant(
            of: _welcome(),
            matching: find.byType(RichText),
          );
          expectTextFits(texts);
          _expectNotCut(texts);
          final retry = _button('Retry');
          expect(retry, findsOneWidget);
          await tester.ensureVisible(retry);
          await tester.pumpAndSettle();
          expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));
          expect(tester.getSize(retry).width, greaterThanOrEqualTo(48));
          expect(_button('Open Home'), findsOneWidget);
          await rig.stop(tester);
        }
      });
    }

    testWidgets('right to left puts the mark on the right and keeps '
        'everything inside the screen', (tester) async {
      _seeds['Den TV'] = _plain(3, onTheWay: 1);
      final rig = await _openWelcome(
        tester,
        size: const Size(320, 640),
        textScale: 2,
        rtl: true,
      );

      expect(tester.takeException(), isNull);
      final mark = tester.getCenter(
        find.descendant(of: _welcome(), matching: find.byType(ServiceMark)),
      );
      final name = tester.getCenter(find.text('Den TV'));
      expect(mark.dx, greaterThan(name.dx));
      final texts = find.descendant(
        of: _welcome(),
        matching: find.byType(RichText),
      );
      expectTextFits(texts);
      _expectNotCut(texts);
      expect(
        tester.getTopLeft(_button('Open Home')).dx,
        greaterThanOrEqualTo(0),
      );
      expect(
        tester.getTopRight(_button('Open Home')).dx,
        lessThanOrEqualTo(320),
      );
      await rig.stop(tester);
    });

    testWidgets('a failed read fits at 320 dp and 3x text', (tester) async {
      _seeds['Den TV'] = _plain(2);
      _setups['Den TV'] = (library) => library.failure = const Unreachable();
      final rig = await _open(
        tester,
        existing: ['Den TV'],
        size: const Size(320, 640),
        textScale: 3,
      );
      final id = await _idOf(rig, 'Den TV');
      rig.router.go(serviceWelcomeLocation(id));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final texts = find.descendant(
        of: _welcome(),
        matching: find.byType(RichText),
      );
      expectTextFits(texts);
      _expectNotCut(texts);
      await rig.stop(tester);
    });

    testWidgets('the screen reader hears the name, the counts, the buttons '
        'and then the posters', (tester) async {
      final semantics = tester.ensureSemantics();
      _seeds['Den TV'] = _plain(6, onTheWay: 2);
      final rig = await _open(
        tester,
        existing: ['Den TV'],
        size: const Size(400, 900),
      );
      final id = await _idOf(rig, 'Den TV');
      rig.router.go(serviceWelcomeLocation(id));
      await tester.pumpAndSettle();

      final spoken = _spoken(tester);
      final name = _at(spoken, 'Den TV');
      final counts = _at(spoken, 'Service added, 6 series, 2 on the way');
      final home = _at(spoken, 'Open Home');
      final rail = _at(spoken, 'Your library');
      final poster = _at(spoken, 'Show 01');
      expect(name, isNonNegative);
      expect(counts, greaterThan(name));
      expect(home, greaterThan(counts));
      expect(rail, greaterThan(home));
      expect(poster, greaterThan(rail));
      semantics.dispose();
      await rig.stop(tester);
    });

    testWidgets('the counts are a live region', (tester) async {
      final semantics = tester.ensureSemantics();
      _seeds['Den TV'] = _plain(6, onTheWay: 2);
      final rig = await _open(tester, existing: ['Den TV']);
      final id = await _idOf(rig, 'Den TV');
      rig.router.go(serviceWelcomeLocation(id));
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(
          find.bySemanticsLabel('Service added, 6 series, 2 on the way'),
        ),
        isSemantics(isLiveRegion: true),
      );
      semantics.dispose();
      await rig.stop(tester);
    });

    testWidgets('the name is a heading and the buttons are named', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final rig = await _openWelcome(tester);

      expect(
        tester.getSemantics(
          find.descendant(of: _welcome(), matching: find.text('Den TV')),
        ),
        isSemantics(isHeader: true),
      );
      expect(
        tester.getSemantics(_button('Open Home')),
        isSemantics(label: 'Open Home', isButton: true, hasTapAction: true),
      );
      semantics.dispose();
      await rig.stop(tester);
    });

    testWidgets('reading is announced as a live region with the same words', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final gate = Completer<void>();
      _setups['Den TV'] = (library) => library.gate = gate;
      final rig = await _open(tester, existing: ['Den TV']);
      final id = await _idOf(rig, 'Den TV');
      rig.router.go(serviceWelcomeLocation(id));
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(find.bySemanticsLabel('Reading the library')),
        isSemantics(isLiveRegion: true),
      );
      gate.complete();
      await tester.pumpAndSettle();
      semantics.dispose();
      await rig.stop(tester);
    });
  });
}

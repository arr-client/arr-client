library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/router.dart';
import 'package:arr_client/app/navigation/shared_link_listener.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/home/home_body.dart';
import 'package:arr_client/features/onboarding/empty_home.dart';
import 'package:arr_client/features/onboarding/shared_link_note.dart';
import 'package:arr_client/features/search/search_screen.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../features/search/search_screen_test.dart' show SearchModule, Server;
import '../text_fits.dart';
import 'navigation_test.dart' show usePhone;
import 'support.dart';

const _imdb = 'https://www.imdb.com/title/tt0133093/';
const _tmdbMovie = 'https://www.themoviedb.org/movie/603-the-matrix';
const _tmdbShow = 'https://www.themoviedb.org/tv/1399-game-of-thrones';
const _waiting = 'A link you shared is waiting.';
const _waitingNoService =
    'A link you shared is waiting. Add a service and it opens from here.';

class _Rig {
  _Rig(this.app, this.servers, this.ids, this.incoming);

  final TestApp app;
  final Map<String, Server> servers;
  final Map<String, String> ids;
  final FakeIncoming incoming;

  Server operator [](String name) => servers[name]!;

  AddCandidate movie(
    String instance,
    String title,
    int tmdb, {
    bool held = false,
  }) => AddCandidate(
    kind: MediaKind.movie,
    title: title,
    year: 1999,
    overview: 'A hacker learns what the world is.',
    externalIds: ExternalIds(tmdbId: tmdb),
    existingRefs: [
      if (held)
        ItemRef(instanceId: ids[instance]!, kind: MediaKind.movie, remoteId: 5),
    ],
    sourceByInstance: {
      ids[instance]!: {'tmdbId': tmdb},
    },
  );

  AddCandidate series(String instance, String title, int tvdb) => AddCandidate(
    kind: MediaKind.series,
    title: title,
    year: 2011,
    overview: 'Noble families fight for a throne.',
    externalIds: ExternalIds(tvdbId: tvdb),
    sourceByInstance: {
      ids[instance]!: {'tvdbId': tvdb},
    },
  );
}

Future<_Rig> _start(
  WidgetTester tester, {
  Map<String, String> instances = const {'Films': 'movies', 'Shows': 'shows'},
  String? launched,
  Size size = const Size(400, 800),
  FakeDeviceLock? lock,
}) async {
  usePhone(tester, size);
  final servers = <String, Server>{};
  final modules = {
    'movies': SearchModule('movies', servers),
    'shows': SearchModule('shows', servers, itemKind: MediaKind.series),
  };
  final incoming = FakeIncoming()..launched = launched;
  final app = await TestApp.start(
    tester,
    modules: modules.values,
    incoming: incoming,
    deviceLock: lock,
  );
  final ids = <String, String>{};
  for (final MapEntry(key: name, value: module) in instances.entries) {
    ids[name] = await app.add(modules[module]!, name);
  }
  await tester.pumpWidget(app.widget);
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 400));
  }
  return _Rig(app, servers, ids, incoming);
}

Future<void> _arrive(WidgetTester tester, _Rig rig, String text) async {
  rig.incoming.arrive(text);
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 400));
  }
}

String? _term(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).controller?.text;

Finder _tab(String text) => find.widgetWithText(Tab, text);

class _Open {
  _Open(this.app, this.router, this.incoming);

  final TestApp app;
  final GoRouter router;
  final FakeIncoming incoming;
}

Future<_Open> _open(
  WidgetTester tester, {
  List<String> instances = const [],
  Size size = const Size(400, 800),
  double textScale = 1,
  bool dark = false,
  bool trueBlack = false,
  bool rtl = false,
  List<Override> overrides = const [],
}) async {
  usePhone(tester, size);
  if (dark) {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  }
  final incoming = FakeIncoming();
  final app = await TestApp.start(tester, incoming: incoming);
  for (final name in instances) {
    await app.add(movies, name);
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
        builder: (context, child) => SharedLinkListener(
          router: router,
          child: Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
          ),
        ),
        routerConfig: router,
      ),
    ),
  );
  await settle(tester);
  await tester.pumpAndSettle();
  return _Open(app, router, incoming);
}

Future<void> _hold(WidgetTester tester, _Open rig, bool withService) async {
  if (withService) {
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
        .read(pendingShareProvider.notifier)
        .hold('/search?term=imdb%3Att0133093');
  } else {
    rig.incoming.arrive(_imdb);
  }
  await tester.pumpAndSettle();
}

Finder _button(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);

void main() {
  group('a title link shared while the app runs', () {
    testWidgets('to a TMDB movie opens Search on that id, as Movies only', (
      tester,
    ) async {
      final rig = await _start(tester);

      await _arrive(tester, rig, _tmdbMovie);

      expect(find.byType(SearchScreen), findsOneWidget);
      expect(_term(tester), 'tmdb:603');
      expect(rig['Films'].terms, ['tmdb:603']);
      expect(rig['Shows'].terms, ['tmdb:603']);
      rig['Films'].answer([rig.movie('Films', 'The Matrix', 603, held: true)]);
      rig['Shows'].answer([]);
      await tester.pumpAndSettle();
      expect(find.text('The Matrix'), findsOneWidget);
      expect(find.text('In Films'), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);
      expect(_tab('Series'), findsNothing);
      await rig.app.stop(tester);
    });

    testWidgets('to a movie that is not in the library shows no In mark', (
      tester,
    ) async {
      final rig = await _start(tester);

      await _arrive(tester, rig, _tmdbMovie);
      rig['Films'].answer([rig.movie('Films', 'The Matrix', 603)]);
      rig['Shows'].answer([]);
      await tester.pumpAndSettle();

      expect(find.text('The Matrix'), findsOneWidget);
      expect(find.textContaining('In Films'), findsNothing);
      await rig.app.stop(tester);
    });

    testWidgets('to a TMDB show opens Search on that id, as Series only', (
      tester,
    ) async {
      final rig = await _start(tester);

      await _arrive(tester, rig, _tmdbShow);

      expect(_term(tester), 'tmdb:1399');
      rig['Films'].answer([]);
      rig['Shows'].answer([rig.series('Shows', 'Game of Thrones', 121361)]);
      await tester.pumpAndSettle();
      expect(find.text('Game of Thrones'), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);
      expect(_tab('Movies'), findsNothing);
      await rig.app.stop(tester);
    });

    testWidgets('to IMDb opens Search on that id with every tab', (
      tester,
    ) async {
      final rig = await _start(tester);

      await _arrive(tester, rig, _imdb);

      expect(_term(tester), 'imdb:tt0133093');
      rig['Films'].answer([rig.movie('Films', 'The Matrix', 603)]);
      rig['Shows'].answer([]);
      await tester.pumpAndSettle();
      expect(_tab('Movies (1)'), findsOneWidget);
      expect(_tab('Series (0)'), findsOneWidget);
      await rig.app.stop(tester);
    });

    testWidgets('to a movie when no service offers movies says so', (
      tester,
    ) async {
      final rig = await _start(tester, instances: {'Shows': 'shows'});

      await _arrive(tester, rig, _tmdbMovie);

      expect(find.byType(SearchScreen), findsOneWidget);
      expect(find.text('No service in this profile offers this.'), findsOne);
      await rig.app.stop(tester);
    });

    testWidgets('keeps one tab only while the term is the one shared', (
      tester,
    ) async {
      final rig = await _start(tester);
      await _arrive(tester, rig, _tmdbMovie);
      rig['Films'].answer([]);
      rig['Shows'].answer([]);
      await tester.pumpAndSettle();
      expect(find.byType(TabBar), findsNothing);

      await tester.enterText(find.byType(TextField), 'tmdb:6034');
      await tester.pumpAndSettle();

      expect(find.byType(Tab), findsNWidgets(2));
      await rig.app.stop(tester);
    });

    testWidgets('to a page of a trusted site that is no title opens nothing', (
      tester,
    ) async {
      final rig = await _start(tester);

      await _arrive(tester, rig, 'https://www.themoviedb.org/person/6384');
      await _arrive(tester, rig, 'https://www.imdb.com/title/tt0133093/a/b');

      expect(find.byType(SearchScreen), findsNothing);
      expect(
        rig
            .app
            .services
            .navigator
            .router!
            .routeInformationProvider
            .value
            .uri
            .path,
        '/',
      );
      await rig.app.stop(tester);
    });

    testWidgets('keeps every tab again when the field is cleared', (
      tester,
    ) async {
      final rig = await _start(tester);
      await _arrive(tester, rig, _tmdbMovie);
      rig['Films'].answer([]);
      rig['Shows'].answer([]);
      await tester.pumpAndSettle();
      expect(find.byType(TabBar), findsNothing);

      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();

      expect(_term(tester), '');
      expect(find.byType(Tab), findsNWidgets(2));
      await rig.app.stop(tester);
    });

    testWidgets('of plain text opens Search with it as the term', (
      tester,
    ) async {
      final rig = await _start(tester);

      await _arrive(tester, rig, 'Dune');

      expect(find.byType(SearchScreen), findsOneWidget);
      expect(_term(tester), 'Dune');
      expect(rig['Films'].terms, ['Dune']);
      expect(rig['Shows'].terms, ['Dune']);
      rig['Films'].answer([]);
      rig['Shows'].answer([]);
      await tester.pumpAndSettle();
      expect(find.byType(TabBar), findsOneWidget);
      await rig.app.stop(tester);
    });

    testWidgets('of text with a link and words follows the link', (
      tester,
    ) async {
      final rig = await _start(tester);

      await _arrive(tester, rig, 'Watch this: $_imdb it is great');

      expect(_term(tester), 'imdb:tt0133093');
      await rig.app.stop(tester);
    });

    testWidgets('of a link that cannot be trusted searches for nothing', (
      tester,
    ) async {
      final rig = await _start(tester);

      await _arrive(tester, rig, 'https://themoviedb.org@evil.com/movie/603');

      expect(find.byType(SearchScreen), findsOneWidget);
      expect(_term(tester), isEmpty);
      expect(rig['Films'].asked, isEmpty);
      expect(rig['Shows'].asked, isEmpty);
      await rig.app.stop(tester);
    });

    testWidgets('of nothing opens Search with no term and asks no one', (
      tester,
    ) async {
      final rig = await _start(tester);

      await _arrive(tester, rig, '   ');

      expect(find.byType(SearchScreen), findsOneWidget);
      expect(_term(tester), isEmpty);
      expect(rig['Films'].asked, isEmpty);
      await rig.app.stop(tester);
    });

    testWidgets('does not land in the recent searches', (tester) async {
      final rig = await _start(tester);

      await _arrive(tester, rig, _tmdbMovie);
      await _arrive(tester, rig, 'Dune');

      final recents = await rig.app.services.preferences.recentSearches(
        await rig.app.activeProfile,
      );
      expect(recents, isEmpty);
      await rig.app.stop(tester);
    });

    testWidgets('back returns to where the app was', (tester) async {
      final rig = await _start(tester);

      await _arrive(tester, rig, _imdb);
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(SearchScreen), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
      await rig.app.stop(tester);
    });

    testWidgets('stops being heard when the app goes', (tester) async {
      final rig = await _start(tester);
      expect(rig.incoming.listening, isTrue);

      await rig.app.stop(tester);

      expect(rig.incoming.closed, 1);
      expect(rig.incoming.listening, isFalse);
    });
  });

  group('a title link that started the app', () {
    testWidgets('opens Search on that id', (tester) async {
      final rig = await _start(tester, launched: _tmdbShow);

      expect(find.byType(SearchScreen), findsOneWidget);
      expect(_term(tester), 'tmdb:1399');
      expect(rig['Shows'].terms, ['tmdb:1399']);
      await rig.app.stop(tester);
    });

    testWidgets('is asked for once', (tester) async {
      final rig = await _start(tester, launched: 'Dune');
      expect(rig['Films'].terms, ['Dune']);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(SearchScreen), findsNothing);
      await rig.app.stop(tester);
    });

    testWidgets('that is nothing leaves Home alone', (tester) async {
      final rig = await _start(tester);

      expect(find.byType(SearchScreen), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
      await rig.app.stop(tester);
    });
  });

  group('a title link shared before any service is saved', () {
    testWidgets('is kept, says so on the welcome, and opens no Search', (
      tester,
    ) async {
      final rig = await _open(tester);

      rig.incoming.arrive(_tmdbMovie);
      await tester.pumpAndSettle();

      expect(find.byType(SearchScreen), findsNothing);
      expect(find.text('Welcome'), findsOneWidget);
      expect(find.text(_waitingNoService), findsOneWidget);
      expect(find.text('Open the link'), findsNothing);
      expect(find.text('Forget the link'), findsOneWidget);
      await rig.app.stop(tester);
    });

    testWidgets('can be forgotten', (tester) async {
      final rig = await _open(tester);
      rig.incoming.arrive(_tmdbMovie);
      await tester.pumpAndSettle();

      await tester.tap(_button('Forget the link'));
      await tester.pumpAndSettle();

      expect(find.textContaining('A link you shared'), findsNothing);
      expect(find.text('Welcome'), findsOneWidget);
      await rig.app.stop(tester);
    });

    testWidgets('is offered once a service is added, and opens its title', (
      tester,
    ) async {
      final rig = await _open(tester);
      rig.incoming.arrive(_tmdbMovie);
      await tester.pumpAndSettle();

      await rig.app.add(movies, 'Films');
      await tester.pumpAndSettle();

      expect(find.text(_waiting), findsOneWidget);
      expect(find.text(_waitingNoService), findsNothing);
      expect(find.byType(SearchScreen), findsNothing);
      await tester.tap(_button('Open the link'));
      await tester.pumpAndSettle();
      expect(find.byType(SearchScreen), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        'tmdb:603',
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.textContaining('A link you shared'), findsNothing);
      await rig.app.stop(tester);
    });

    testWidgets('can be forgotten after a service is added', (tester) async {
      final rig = await _open(tester);
      rig.incoming.arrive(_imdb);
      await tester.pumpAndSettle();
      await rig.app.add(movies, 'Films');
      await tester.pumpAndSettle();

      await tester.tap(_button('Forget the link'));
      await tester.pumpAndSettle();

      expect(find.textContaining('A link you shared'), findsNothing);
      expect(find.byType(SearchScreen), findsNothing);
      await rig.app.stop(tester);
    });

    testWidgets('is replaced by the next one that is shared', (tester) async {
      final rig = await _open(tester);
      rig.incoming.arrive(_tmdbMovie);
      await tester.pumpAndSettle();
      rig.incoming.arrive(_imdb);
      await tester.pumpAndSettle();
      await rig.app.add(movies, 'Films');
      await tester.pumpAndSettle();

      await tester.tap(_button('Open the link'));
      await tester.pumpAndSettle();

      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        'imdb:tt0133093',
      );
      await rig.app.stop(tester);
    });

    testWidgets('that started the app is kept as well', (tester) async {
      usePhone(tester);
      final incoming = FakeIncoming()..launched = _imdb;
      final app = await TestApp.start(tester, incoming: incoming);
      await app.pump(tester);

      expect(find.byType(SearchScreen), findsNothing);
      expect(find.text(_waitingNoService), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('is kept when the saved services cannot be read', (
      tester,
    ) async {
      final rig = await _open(tester, instances: ['Films']);
      await tester.runAsync(rig.app.services.database.close);

      rig.incoming.arrive(_imdb);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();

      expect(find.byType(SearchScreen), findsNothing);
      expect(
        ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
            .read(pendingShareProvider),
        isNotNull,
      );
      await rig.app.stop(tester);
    });

    testWidgets('is kept when there is no active profile', (tester) async {
      final rig = await _open(tester, instances: ['Films']);
      await rig.app.services.database.customStatement(
        'UPDATE app_preferences SET active_profile_id = NULL',
      );
      await tester.pumpAndSettle();

      rig.incoming.arrive(_imdb);
      await tester.pumpAndSettle();

      expect(find.byType(SearchScreen), findsNothing);
      expect(
        ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
            .read(pendingShareProvider),
        isNotNull,
      );
      await rig.app.stop(tester);
    });

    testWidgets('is not opened when the app has gone while it was read', (
      tester,
    ) async {
      final rig = await _open(tester, instances: ['Films']);

      rig.incoming.arrive(_imdb);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );

      expect(tester.takeException(), isNull);
      expect(rig.router.routerDelegate.currentConfiguration.uri.path, '/');
      await rig.app.stop(tester);
    });

    testWidgets('is not kept when a service is saved', (tester) async {
      final rig = await _open(tester, instances: ['Films']);

      rig.incoming.arrive(_imdb);
      await tester.pumpAndSettle();

      expect(find.byType(SearchScreen), findsOneWidget);
      expect(find.textContaining('A link you shared'), findsNothing);
      expect(
        ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
            .read(pendingShareProvider),
        isNull,
      );
      await rig.app.stop(tester);
    });

    testWidgets('that waits is dropped by a link that opens at once', (
      tester,
    ) async {
      final rig = await _open(tester);
      rig.incoming.arrive(_tmdbMovie);
      await tester.pumpAndSettle();
      await rig.app.add(movies, 'Films');
      await tester.pumpAndSettle();
      expect(find.text(_waiting), findsOneWidget);

      rig.incoming.arrive(_imdb);
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.textContaining('A link you shared'), findsNothing);
      await rig.app.stop(tester);
    });
  });

  group('the note about a link that waits', () {
    final sizes = [1.0, 1.3, 1.5, 2.0, 2.5, 3.0];
    for (final withService in [false, true]) {
      for (final scale in sizes) {
        for (final mode in ['light', 'dark', 'true black']) {
          testWidgets('is whole and reachable at $scale in $mode on 320 dp '
              '${withService ? 'with' : 'without'} a service', (tester) async {
            final rig = await _open(
              tester,
              instances: withService ? ['Films'] : [],
              size: const Size(narrowWidth, 640),
              textScale: scale,
              dark: mode != 'light',
              trueBlack: mode == 'true black',
            );
            await _hold(tester, rig, withService);

            final text = find.text(withService ? _waiting : _waitingNoService);
            expect(text, findsOneWidget);
            final paragraph = tester.renderObject<RenderParagraph>(text);
            expect(paragraph.textScaler.scale(10), closeTo(10 * scale, 0.01));
            expect(tester.takeException(), isNull);
            expectTextFits(find.byType(RichText));
            final note = tester.getRect(
              find.byType(SingleChildScrollView).first,
            );
            expect(note.height, lessThanOrEqualTo(640 * 0.45 + 0.5));
            if (scale == 1.0) {
              final scrollable = tester.state<ScrollableState>(
                find
                    .descendant(
                      of: find.byType(SharedLinkHold),
                      matching: find.byType(Scrollable),
                    )
                    .first,
              );
              expect(scrollable.position.maxScrollExtent, 0);
            }
            final below = withService
                ? find.byType(HomeBody)
                : find.byType(EmptyHome);
            expect(below, findsOneWidget);
            expect(tester.getRect(below).height, greaterThan(640 * 0.3));
            for (final label in [
              if (withService) 'Open the link',
              'Forget the link',
            ]) {
              final button = _button(label);
              await tester.ensureVisible(button);
              await tester.pumpAndSettle();
              final size = tester.getSize(button);
              expect(size.height, greaterThanOrEqualTo(48), reason: label);
              expect(size.width, greaterThanOrEqualTo(48), reason: label);
              final view = Offset.zero & tester.view.physicalSize;
              expect(view.contains(tester.getCenter(button)), isTrue);
            }
            await rig.app.stop(tester);
          });
        }
      }
    }

    testWidgets('with a service has two 48 dp buttons at 3.0 on 320 dp', (
      tester,
    ) async {
      final rig = await _open(
        tester,
        instances: ['Films'],
        size: const Size(narrowWidth, 640),
        textScale: 3,
      );
      await _hold(tester, rig, true);

      final text = find.text(_waiting);
      expect(text, findsOneWidget);
      expect(
        tester.renderObject<RenderParagraph>(text).textScaler.scale(10),
        closeTo(30, 0.01),
      );
      for (final label in ['Open the link', 'Forget the link']) {
        final button = _button(label);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(button).width, greaterThanOrEqualTo(48));
        expect(
          (Offset.zero & tester.view.physicalSize).contains(
            tester.getCenter(button),
          ),
          isTrue,
        );
      }
      expectTextFits(find.byType(RichText));
      await expectAccessibleThroughout(tester);
      await rig.app.stop(tester);
    });

    testWidgets('without a service is accessible at 3.0 on 320 dp', (
      tester,
    ) async {
      final rig = await _open(
        tester,
        size: const Size(narrowWidth, 640),
        textScale: 3,
      );
      rig.incoming.arrive(_imdb);
      await tester.pumpAndSettle();

      await expectAccessibleThroughout(tester);
      await rig.app.stop(tester);
    });

    testWidgets('reads as a live region the screen reader announces', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final rig = await _open(tester);
      rig.incoming.arrive(_imdb);
      await tester.pumpAndSettle();

      final node = tester.getSemantics(find.text(_waitingNoService));
      expect(node.label, _waitingNoService);
      expect(node.flagsCollection.isLiveRegion, isTrue);
      expect(find.bySemanticsLabel('Forget the link'), findsOneWidget);
      semantics.dispose();
      await rig.app.stop(tester);
    });

    testWidgets('reads from right to left', (tester) async {
      final rig = await _open(
        tester,
        size: const Size(narrowWidth, 640),
        textScale: 2,
        rtl: true,
      );
      rig.incoming.arrive(_imdb);
      await tester.pumpAndSettle();

      final text = find.text(_waitingNoService);
      final forget = _button('Forget the link');
      expect(tester.takeException(), isNull);
      expect(
        tester.renderObject<RenderParagraph>(text).textDirection,
        TextDirection.rtl,
      );
      expect(tester.getRect(forget).right, greaterThan(160));
      expect(tester.getRect(text).right, closeTo(320 - 16, 24));
      await expectAccessibleThroughout(tester);
      await rig.app.stop(tester);
    });
  });
}

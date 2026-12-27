import 'dart:async';

import 'package:bazarr/bazarr_module.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/empty_state_checks.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _main = '/instances/$instanceId/bazarr/subtitles';
const _providers = '$_main/providers';
const _profiles = '$_main/profiles';
const _movieSearch = '$_main/movies/1/search';

const _providersNone =
    'No subtitle providers are turned on yet. Bazarr finds no subtitles without one.';
const _providersStale =
    'Bazarr listed no subtitle providers when it was last read.';
const _profilesNone =
    'No language profiles yet. Bazarr searches no title without one.';
const _profilesStale =
    'Bazarr listed no language profiles when it was last read.';
const _searchNone =
    'Nothing found. No provider offered a subtitle for this title.';
const _searchStale = 'Nothing was found when this search was last read.';
const _seeProviders = 'See the providers';

FakeBazarr _server() => FakeBazarr()
  ..routes['GET providers'] = jsonAnswer({'data': <Object?>[]})
  ..routes['GET providers/movies'] = jsonAnswer({'data': <Object?>[]})
  ..routes['GET system/languages/profiles'] = jsonAnswer(<Object?>[]);

Future<FakeBazarr> _open(
  WidgetTester tester,
  String location, {
  FakeBazarr? server,
  Size size = const Size(400, 800),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final opened = server ?? _server();
  final harness = Harness(latest, opened);
  final module = BazarrModule();
  final router = GoRouter(
    initialLocation: location,
    routes: [
      for (final screen in module.routes())
        GoRoute(
          path: '/instances/:instanceId/${screen.path}',
          builder: (context, state) => screen.builder(
            context,
            harness.context,
            {...state.pathParameters, ...state.uri.queryParameters},
          ),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp.router(
        theme: brightness == Brightness.light
            ? ArrTheme.light()
            : ArrTheme.dark(trueBlack: trueBlack),
        localizationsDelegates: const [
          BazarrLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return opened;
}

Future<void> _goStale(
  WidgetTester tester,
  FakeBazarr server,
  String tooltip,
) async {
  server.down = failedAnswer(const Unreachable());
  await tester.tap(find.byTooltip(tooltip));
  await tester.pumpAndSettle();
  expect(find.byType(StaleNotice), findsOneWidget);
}

void main() {
  group('no providers', () {
    testWidgets('leads with the plain state and its consequence', (
      tester,
    ) async {
      await _open(tester, _providers);

      expect(find.text(_providersNone), findsOneWidget);
      expect(find.byIcon(Icons.dns_outlined), findsWidgets);
      expect(find.textContaining('has no subtitle providers'), findsNothing);
      expectColourNotAlone(tester);
    });

    testWidgets('an old empty list says so and keeps the consequence out', (
      tester,
    ) async {
      final server = await _open(tester, _providers);
      await _goStale(tester, server, 'Refresh');

      expect(find.text(_providersStale), findsOneWidget);
      expect(find.text(_providersNone), findsNothing);
    });

    testWidgets('a failed read is no empty state', (tester) async {
      final server = _server()..down = failedAnswer(const Unreachable());
      await _open(tester, _providers, server: server);

      expect(find.text('Retry'), findsOneWidget);
      expect(find.text(_providersNone), findsNothing);
      expect(find.text(_providersStale), findsNothing);
    });
  });

  group('no language profiles', () {
    testWidgets('leads with the plain state and its consequence', (
      tester,
    ) async {
      await _open(tester, _profiles);

      expect(find.text(_profilesNone), findsOneWidget);
      expect(find.byIcon(Icons.translate), findsWidgets);
      expect(find.textContaining('has no language profiles'), findsNothing);
      expectColourNotAlone(tester);
    });

    testWidgets('an old empty list says so', (tester) async {
      final server = await _open(tester, _profiles);
      await _goStale(tester, server, 'Refresh');

      expect(find.text(_profilesStale), findsOneWidget);
      expect(find.text(_profilesNone), findsNothing);
    });

    testWidgets('a failed read is no empty state', (tester) async {
      final server = _server()..down = failedAnswer(const Unreachable());
      await _open(tester, _profiles, server: server);

      expect(find.text('Retry'), findsOneWidget);
      expect(find.text(_profilesNone), findsNothing);
      expect(find.text(_profilesStale), findsNothing);
    });
  });

  group('a manual search that finds nothing', () {
    testWidgets('says so plainly with an icon and one next step', (
      tester,
    ) async {
      await _open(tester, _movieSearch);

      expect(find.text(_searchNone), findsOneWidget);
      expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
      expect(find.text(_seeProviders), findsOneWidget);
      expect(find.text('The providers offered no subtitles.'), findsNothing);
      expectColourNotAlone(tester);
    });

    testWidgets('See providers is at least 48 dp tall and wide', (
      tester,
    ) async {
      await _open(tester, _movieSearch);

      expectButtonAtLeast48(tester, _seeProviders);
    });

    testWidgets('See providers opens the providers', (tester) async {
      await _open(tester, _movieSearch);

      await tester.tap(find.text(_seeProviders));
      await tester.pumpAndSettle();

      expect(find.text('Providers'), findsOneWidget);
    });

    testWidgets('a search again that fails shows the failure, not the words', (
      tester,
    ) async {
      final server = await _open(tester, _movieSearch);
      expect(find.text(_searchNone), findsOneWidget);
      server.down = failedAnswer(const Unreachable());

      await tester.tap(find.byTooltip('Search again'));
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsOneWidget);
      expect(find.text(_searchNone), findsNothing);
      expect(find.text(_searchStale), findsNothing);
      expect(find.text(_seeProviders), findsNothing);
    });

    testWidgets('a search that is still running is no empty state', (
      tester,
    ) async {
      final server = _server();
      final gate = Completer<void>();
      final held = _Held(server, gate);
      await _openHeld(tester, held);

      expect(find.text(_searchNone), findsNothing);
      expect(find.text(_searchStale), findsNothing);
      gate.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('a failed search is no empty state', (tester) async {
      final server = _server()..down = failedAnswer(const Unreachable());
      await _open(tester, _movieSearch, server: server);

      expect(find.text(_searchNone), findsNothing);
      expect(find.text(_searchStale), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('at 320 x 640', () {
    const screen = Size(320, 640);
    for (final theme in emptyThemes) {
      for (final scale in emptyTextScales) {
        final label = '$scale times text, ${emptyThemeName(theme)}';
        for (final (name, location, words) in [
          ('no providers', _providers, _providersNone),
          ('no language profiles', _profiles, _profilesNone),
          ('an empty manual search', _movieSearch, _searchNone),
        ]) {
          testWidgets('$name at $label', (tester) async {
            await _open(
              tester,
              location,
              size: screen,
              textScale: scale,
              brightness: theme.$1,
              trueBlack: theme.$2,
            );

            expect(tester.takeException(), isNull);
            expectWordsFit(tester, find.text(words), screen);
            if (location == _movieSearch) {
              expectButtonOnScreen(tester, _seeProviders, screen);
              expectButtonAtLeast48(tester, _seeProviders);
            }
          });
        }
      }
    }
  });
}

class _Held extends FakeBazarr {
  _Held(FakeBazarr inner, this.gate) {
    routes.addAll(inner.routes);
  }

  final Completer<void> gate;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    await gate.future;
    return super.send(request);
  }
}

Future<void> _openHeld(WidgetTester tester, FakeBazarr server) =>
    _open(tester, _movieSearch, server: server, settle: false);

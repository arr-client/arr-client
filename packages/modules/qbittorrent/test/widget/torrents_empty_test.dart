import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qbittorrent/qbittorrent_module.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/empty_state_checks.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _location = '/instances/i1/qbittorrent/torrents';

const _fresh = 'Nothing is downloading right now.';
const _note = 'qBittorrent lists no torrents at all.';
const _stale = 'qBittorrent listed no torrents when it was last read.';
const _noMatch = 'Nothing matches. Try another word or clear the filters.';
const _noMatchStale =
    'No torrent in the list as last read matches the filters or the name.';
const _showEvery = 'Show every torrent';

class _Server {
  _Server(this.answer);

  Answer Function(int rid) answer;

  Completer<void>? gate;

  late final FakeHttp http = FakeHttp((request) {
    return answer(int.parse(request.query['rid']!.single));
  });

  late final ServiceHttpClient client = _Gated(this);
}

class _Gated implements ServiceHttpClient {
  _Gated(this.server);

  final _Server server;

  @override
  Future<Answer> send(ServiceRequest request) async {
    if (server.gate case final gate?) await gate.future;
    return server.http.send(request);
  }
}

Map<String, Object?> _emptyWithStrip() => {
  ...maindata('5.3.1', 'maindata_states.json'),
  'torrents': <String, Object?>{},
};

Map<String, Object?> _emptyWithoutStrip() =>
    {...maindata('5.3.1'), 'torrents': <String, Object?>{}}
      ..remove('server_state');

Map<String, Object?> _some() => maindata('5.3.1');

Future<void> _open(
  WidgetTester tester,
  _Server server, {
  Size size = const Size(400, 3000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final instance = context(server.client);
  final module = QbittorrentModule();
  final router = GoRouter(
    initialLocation: _location,
    routes: [
      for (final screen in module.routes())
        GoRoute(
          path: '/instances/:instanceId/${screen.path}',
          builder: (context, state) => screen.builder(context, instance, {
            ...state.pathParameters,
            ...state.uri.queryParameters,
          }),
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
          QbittorrentLocalizations.delegate,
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
}

Future<void> _pull(WidgetTester tester) async {
  unawaited(
    tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
  );
  await tester.pumpAndSettle();
}

Future<void> _goStale(WidgetTester tester, _Server server) async {
  server.answer = (_) => error(const Unreachable());
  await _pull(tester);
  expect(find.byType(StaleNotice), findsOneWidget);
}

void main() {
  final variants = <String, Map<String, Object?> Function()>{
    'with the speed strip': _emptyWithStrip,
    'without the speed strip': _emptyWithoutStrip,
  };

  for (final MapEntry(key: name, value: body) in variants.entries) {
    group('no torrents $name', () {
      testWidgets('leads with the plain state and a quiet second sentence', (
        tester,
      ) async {
        await _open(tester, _Server((_) => json(body())));

        expect(find.text(_fresh), findsOneWidget);
        expect(find.text(_note), findsOneWidget);
        expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
        expect(find.textContaining('has no torrents'), findsNothing);
        expectColourNotAlone(tester);
      });

      testWidgets('an old empty read says so and gives no good news', (
        tester,
      ) async {
        final server = _Server((_) => json(body()));
        await _open(tester, server);
        await _goStale(tester, server);

        expect(find.text(_stale), findsOneWidget);
        expect(find.text(_fresh), findsNothing);
        expect(find.text(_note), findsNothing);
      });

      testWidgets('a read that is still loading is no empty state', (
        tester,
      ) async {
        final server = _Server((_) => json(body()))..gate = Completer<void>();
        await _open(tester, server, settle: false);

        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text(_fresh), findsNothing);
        expect(find.text(_stale), findsNothing);
        server.gate!.complete();
        await tester.pumpAndSettle();
      });

      testWidgets('a failed read is no empty state', (tester) async {
        await _open(tester, _Server((_) => error(const Unreachable())));

        expect(find.byType(FilledButton), findsOneWidget);
        expect(find.text(_fresh), findsNothing);
        expect(find.text(_stale), findsNothing);
        expect(find.text(_note), findsNothing);
      });
    });
  }

  group('nothing matches the filters', () {
    Future<void> narrow(WidgetTester tester) async {
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();
    }

    testWidgets('says so in plain words with an icon and one button', (
      tester,
    ) async {
      await _open(tester, _Server((_) => json(_some())));
      await narrow(tester);

      expect(find.text(_noMatch), findsOneWidget);
      expect(find.byIcon(Icons.filter_alt_off_outlined), findsOneWidget);
      expect(find.text(_showEvery), findsOneWidget);
      expect(find.textContaining('No torrent matches'), findsNothing);
    });

    testWidgets('the button is at least 48 dp tall and wide', (tester) async {
      await _open(tester, _Server((_) => json(_some())));
      await narrow(tester);

      expectButtonAtLeast48(tester, _showEvery);
    });

    testWidgets('the button shows every torrent again', (tester) async {
      await _open(tester, _Server((_) => json(_some())));
      await narrow(tester);

      await tester.tap(find.text(_showEvery));
      await tester.pumpAndSettle();

      expect(find.text(_noMatch), findsNothing);
      expect(find.byType(StateAccent), findsWidgets);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '',
      );
    });

    testWidgets('an old list says the match was of the last read', (
      tester,
    ) async {
      final server = _Server((_) => json(_some()));
      await _open(tester, server);
      await _goStale(tester, server);
      await narrow(tester);

      expect(find.text(_noMatchStale), findsOneWidget);
      expect(find.text(_noMatch), findsNothing);
      expect(find.text(_showEvery), findsOneWidget);
      expectButtonAtLeast48(tester, _showEvery);
    });
  });

  group('at 320 x 640', () {
    const screen = Size(320, 640);
    for (final theme in emptyThemes) {
      for (final scale in emptyTextScales) {
        final label = '$scale times text, ${emptyThemeName(theme)}';
        for (final MapEntry(key: name, value: body) in variants.entries) {
          testWidgets('no torrents $name at $label', (tester) async {
            await _open(
              tester,
              _Server((_) => json(body())),
              size: screen,
              textScale: scale,
              brightness: theme.$1,
              trueBlack: theme.$2,
            );

            expect(tester.takeException(), isNull);
            await tester.scrollUntilVisible(find.text(_note), 100);
            await tester.pumpAndSettle();
            expectWordsFit(tester, find.text(_fresh), screen);
            expectWordsFit(tester, find.text(_note), screen);
          });
        }
        testWidgets('nothing matches at $label', (tester) async {
          await _open(
            tester,
            _Server((_) => json(_some())),
            size: screen,
            textScale: scale,
            brightness: theme.$1,
            trueBlack: theme.$2,
          );
          await tester.enterText(find.byType(TextField), 'zzz');
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          await tester.ensureVisible(find.text(_noMatch));
          await tester.pumpAndSettle();
          expectWordsFit(tester, find.text(_noMatch), screen);
          await tester.ensureVisible(find.text(_showEvery));
          await tester.pumpAndSettle();
          expectButtonOnScreen(tester, _showEvery, screen);
          expectButtonAtLeast48(tester, _showEvery);
        });
      }
    }
  });
}

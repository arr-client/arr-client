import 'package:bazarr/bazarr_module.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _main = '/instances/$instanceId/bazarr/subtitles';

enum _Look { light, dark, trueBlack }

ThemeData _theme(_Look look) => switch (look) {
  _Look.light => ArrTheme.light(),
  _Look.dark => ArrTheme.dark(),
  _Look.trueBlack => ArrTheme.dark(trueBlack: true),
};

Future<void> _history(
  WidgetTester tester, {
  FakeBazarr? server,
  Size size = const Size(400, 3000),
  double textScale = 1,
  _Look look = _Look.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = Harness(latest, server);
  final module = BazarrModule();
  final router = GoRouter(
    initialLocation: _main,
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
        theme: _theme(look),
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
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('History'));
  await tester.tap(find.text('History'));
  await tester.pumpAndSettle();
}

Map<String, Object?> _days(int movies, int episodes) => {
  'movies': [
    {'date': '2026-12-15', 'count': movies},
  ],
  'series': [
    {'date': '2026-12-15', 'count': episodes},
  ],
};

void main() {
  testWidgets('shows the downloads of the last 7 and 30 days in words', (
    tester,
  ) async {
    await _history(tester);

    expect(find.text('Subtitles downloaded'), findsOneWidget);
    expect(find.text('Last 7 days'), findsOneWidget);
    expect(find.text('Last 30 days'), findsOneWidget);
    expect(find.text('4 movies, 3 episodes'), findsOneWidget);
    expect(find.text('7 movies, 7 episodes'), findsOneWidget);
    expect(find.byIcon(Icons.download_done_outlined), findsNWidgets(2));
    expect(
      find.bySemanticsLabel('Last 7 days. 4 movies, 3 episodes'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Downloads, manual downloads and upgrades, as Bazarr counts them.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('says one movie and no episodes in words', (tester) async {
    final server = FakeBazarr();
    server.routes['GET history/stats?week'] = jsonAnswer(_days(1, 0));
    await _history(tester, server: server);

    expect(find.text('1 movie, 0 episodes'), findsOneWidget);
  });

  testWidgets('says the figures failed and keeps the history', (tester) async {
    final server = FakeBazarr();
    server.routes['GET history/stats?week'] = failedAnswer(const Unreachable());
    await _history(tester, server: server);

    expect(
      find.textContaining('The download figures could not be read.'),
      findsOneWidget,
    );
    expect(find.text('Last 7 days'), findsNothing);
    expect(find.byType(ListTile), findsWidgets);
  });

  testWidgets('tries the figures again from the refresh button', (
    tester,
  ) async {
    final server = FakeBazarr();
    server.routes['GET history/stats?week'] = failedAnswer(const Unreachable());
    await _history(tester, server: server);
    server.routes['GET history/stats?week'] = jsonAnswer(_days(2, 5));

    await tester.tap(find.byTooltip('Refresh').first);
    await tester.pumpAndSettle();

    expect(find.text('2 movies, 5 episodes'), findsOneWidget);
  });

  for (final look in _Look.values) {
    for (final scale in [2.0, 3.0]) {
      testWidgets('fits 320 dp at ${scale * 100}% text, ${look.name}', (
        tester,
      ) async {
        await _history(
          tester,
          size: const Size(320, 640),
          textScale: scale,
          look: look,
        );

        expect(find.text('Last 30 days'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets(
        'the failure fits 320 dp at ${scale * 100}% text, ${look.name}',
        (tester) async {
          final server = FakeBazarr();
          server.routes['GET history/stats?week'] = failedAnswer(
            const Unreachable(),
          );
          await _history(
            tester,
            server: server,
            size: const Size(320, 640),
            textScale: scale,
            look: look,
          );

          expect(
            find.textContaining('The download figures could not be read.'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}

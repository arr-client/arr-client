import 'package:bazarr/bazarr_module.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _main = '/instances/$instanceId/bazarr/subtitles';
const _providers = '$_main/providers';
const _movieSearch = '$_main/movies/1/search';

const _password = 'PASSWORD0123456789abcdef';

enum _Look { light, dark, trueBlack }

ThemeData _theme(_Look look) => switch (look) {
  _Look.light => ArrTheme.light(),
  _Look.dark => ArrTheme.dark(),
  _Look.trueBlack => ArrTheme.dark(trueBlack: true),
};

List<Map<String, Object?>> _wire() => [
  {'name': 'zeta', 'status': 'Good', 'retry': '-'},
  {
    'name': 'yifysubtitles',
    'status': 'ConfigurationError',
    'retry': 'in 12 hours',
  },
  {'name': 'omega', 'status': 'ServiceUnavailable', 'retry': '-'},
  {'name': 'mystery', 'status': null, 'retry': null},
];

FakeBazarr _server([Object? body]) =>
    FakeBazarr()
      ..routes['GET providers'] = jsonAnswer(body ?? {'data': _wire()});

Future<Harness> _open(
  WidgetTester tester,
  String location, {
  FakeBazarr? server,
  Size size = const Size(400, 3000),
  double textScale = 1,
  _Look look = _Look.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = Harness(latest, server ?? _server());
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
  return harness;
}

double _top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text)).dy;

void main() {
  testWidgets('lists the throttled first, with words, icons and reasons', (
    tester,
  ) async {
    final harness = await _open(tester, _providers);

    expect(harness.server.sent, ['GET providers']);
    expect(find.text('Providers'), findsOneWidget);
    expect(find.text('Throttled'), findsOneWidget);
    expect(find.text('Reason: ConfigurationError'), findsOneWidget);
    expect(find.text('Tries again in 12 hours'), findsOneWidget);
    expect(find.text('Not working'), findsOneWidget);
    expect(find.text('Reason: ServiceUnavailable'), findsOneWidget);
    expect(find.text('Status unknown'), findsOneWidget);
    expect(find.text('Good'), findsOneWidget);
    expect(
      [
        _top(tester, 'yifysubtitles'),
        _top(tester, 'omega'),
        _top(tester, 'mystery'),
        _top(tester, 'zeta'),
      ],
      orderedEquals(
        [
          for (final name in ['yifysubtitles', 'omega', 'mystery', 'zeta'])
            _top(tester, name),
        ]..sort(),
      ),
    );
    expect(find.byIcon(Icons.timer_outlined), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.byIcon(Icons.help_outline), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
  });

  testWidgets('colours the states with the shared state colours', (
    tester,
  ) async {
    await _open(tester, _providers);
    final colors = ItemStateColors.light;

    Color accentOf(String name) {
      final badge = find.ancestor(
        of: find.text(name),
        matching: find.byType(StateAccent),
      );
      return tester.widget<StateAccent>(badge.first).tone!.accent;
    }

    expect(accentOf('zeta'), colors.downloaded.accent);
    expect(accentOf('yifysubtitles'), colors.needsAttention.accent);
    expect(accentOf('omega'), colors.missing.accent);
    expect(accentOf('mystery'), colors.unmonitored.accent);
  });

  testWidgets('says the state first to a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, _providers);

    expect(
      find.bySemanticsLabel(
        'Throttled. yifysubtitles. Reason: ConfigurationError. '
        'Tries again in 12 hours',
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Good. zeta'), findsOneWidget);
    expect(find.bySemanticsLabel('Status unknown. mystery'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('is read only and says where a reset is done', (tester) async {
    final harness = await _open(tester, _providers);

    expect(
      find.text('Read only. Resetting throttled providers is done in Bazarr.'),
      findsOneWidget,
    );
    expect(find.textContaining('Reset', findRichText: true), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(TextButton), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.byType(Switch), findsNothing);
    expect([
      for (final request in harness.server.requests)
        if (request.method != HttpMethod.get) request,
    ], isEmpty);
  });

  testWidgets('shows no account detail, whatever the answer carries', (
    tester,
  ) async {
    final poisoned = [
      for (final record in _wire())
        {
          ...record,
          'username': 'USER0123456789abcdef',
          'password': _password,
          'token': 'TOKEN0123456789abcdef',
          'apikey': 'APIKEY0123456789abcdef',
        },
    ];
    final semantics = tester.ensureSemantics();
    final harness = await _open(
      tester,
      _providers,
      server: _server({'data': poisoned, 'password': _password}),
    );

    final shown = [
      for (final element in find.byType(Text).evaluate())
        (element.widget as Text).data ?? '',
    ].join('\n');
    expect(shown, isNot(contains(_password)));
    expect(shown, isNot(contains('USER0123456789abcdef')));
    expect(shown, isNot(contains('TOKEN0123456789abcdef')));
    expect(shown, isNot(contains('APIKEY0123456789abcdef')));
    expect(
      find.bySemanticsLabel(RegExp('PASSWORD|TOKEN|APIKEY|USER0')),
      findsNothing,
    );
    expect(harness.server.sent, ['GET providers']);
    semantics.dispose();
  });

  testWidgets('says when Bazarr has no providers', (tester) async {
    await _open(tester, _providers, server: _server({'data': <Object?>[]}));

    expect(
      find.text(
        'No subtitle providers are turned on yet. Bazarr finds no subtitles without one.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('offers a retry when the read fails and reads again', (
    tester,
  ) async {
    final server = _server()..down = failedAnswer(const Unreachable());
    final harness = await _open(tester, _providers, server: server);

    expect(find.text('Retry'), findsOneWidget);
    server.down = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Throttled'), findsOneWidget);
    expect(
      harness.server.sent.where((r) => r == 'GET providers').length,
      greaterThan(1),
    );
  });

  testWidgets('keeps what was read when a refresh fails', (tester) async {
    final server = _server();
    await _open(tester, _providers, server: server);

    server.down = failedAnswer(const Unreachable());
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.text('yifysubtitles'), findsOneWidget);
    expect(find.text('Throttled'), findsOneWidget);
  });

  testWidgets('opens from the Subtitles page', (tester) async {
    final harness = await _open(tester, _main);
    expect(harness.server.sent, isNot(contains('GET providers')));

    await tester.tap(find.byTooltip('See the providers'));
    await tester.pumpAndSettle();

    expect(find.text('Providers'), findsOneWidget);
    expect(find.text('yifysubtitles'), findsOneWidget);
    expect(harness.server.sent, contains('GET providers'));
  });

  testWidgets('offers the providers when a manual search found nothing', (
    tester,
  ) async {
    final server = _server()
      ..routes['GET providers/movies'] = jsonAnswer({'data': <Object?>[]});
    final harness = await _open(tester, _movieSearch, server: server);

    expect(
      find.text(
        'Nothing found. No provider offered a subtitle for this title.',
      ),
      findsOneWidget,
    );
    expect(harness.server.sent, isNot(contains('GET providers')));

    await tester.tap(find.text('See the providers'));
    await tester.pumpAndSettle();

    expect(find.text('Throttled'), findsOneWidget);
    expect(harness.server.sent, contains('GET providers'));
  });

  testWidgets('does not offer the providers beside found subtitles', (
    tester,
  ) async {
    await _open(tester, _movieSearch);

    expect(find.text('See the providers'), findsNothing);
  });

  for (final look in _Look.values) {
    for (final scale in [2.0, 3.0]) {
      testWidgets('fits $scale text on 320 dp, ${look.name}', (tester) async {
        final longName = List.filled(10, 'Extraordinarylongprovider').join(' ');
        final wire = _wire();
        wire[1]['name'] = longName;
        final semantics = tester.ensureSemantics();

        await _open(
          tester,
          _providers,
          server: _server({'data': wire}),
          size: const Size(320, 640),
          textScale: scale,
          look: look,
        );

        await tester.scrollUntilVisible(
          find.text(longName),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull);
        expectTextFits(
          find.descendant(
            of: find.byType(StateAccent),
            matching: find.byType(RichText),
          ),
        );
        expectTextFits(find.text(longName));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      });
    }
  }
}

import 'dart:async';

import 'package:bazarr/bazarr_module.dart';
import 'package:bazarr/src/screens/read_controllers.dart';
import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _main = '/instances/$instanceId/bazarr/subtitles';
const _providers = '$_main/providers';

enum _Look { light, dark, trueBlack }

ThemeData _theme(_Look look) => switch (look) {
  _Look.light => ArrTheme.light(),
  _Look.dark => ArrTheme.dark(),
  _Look.trueBlack => ArrTheme.dark(trueBlack: true),
};

class _Clock {
  DateTime now = DateTime.now();

  void add(Duration by) => now = now.add(by);
}

FakeBazarr _server(String version, [Object? body]) => FakeBazarr(version)
  ..routes['GET providers'] = jsonAnswer(body ?? fixture('providers', version));

class _Gated extends FakeBazarr {
  _Gated(super.version);

  Completer<void>? gate;

  var running = 0;

  var widest = 0;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    running++;
    if (running > widest) widest = running;
    final hold = gate;
    if (hold != null) await hold.future;
    final answer = await super.send(request);
    running--;
    return answer;
  }
}

class _Opened {
  _Opened(this.harness, this.router, this.clock);

  final Harness harness;

  final GoRouter router;

  final _Clock clock;

  int get reads =>
      harness.server.sent.where((r) => r == 'GET providers').length;
}

Future<_Opened> _open(
  WidgetTester tester, {
  String version = latest,
  FakeBazarr? server,
  Size size = const Size(400, 3000),
  double textScale = 1,
  _Look look = _Look.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final clock = _Clock();
  final harness = Harness(version, server ?? _server(version));
  final module = BazarrModule();
  final router = GoRouter(
    initialLocation: _providers,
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
      overrides: [readClockProvider.overrideWithValue(() => clock.now)],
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
  return _Opened(harness, router, clock);
}

Future<void> _wait(WidgetTester tester, _Opened opened, Duration by) async {
  opened.clock.add(by);
  await tester.pump(by);
  await tester.pump();
}

void _background(WidgetTester tester) {
  for (final step in const [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(step);
  }
}

void _foreground(WidgetTester tester) {
  for (final step in const [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(step);
  }
}

void main() {
  for (final version in versions) {
    group('Bazarr $version', () {
      testWidgets('says read just now, then the age, never a clock time', (
        tester,
      ) async {
        final opened = await _open(tester, version: version);

        expect(find.text('Read just now'), findsOneWidget);
        expect(
          find.textContaining(RegExp(r'Today|Yesterday|\d:\d\d')),
          findsNothing,
        );

        await _wait(tester, opened, const Duration(seconds: 30));
        expect(find.text('Read just now'), findsOneWidget);
        expect(find.textContaining('as read'), findsNothing);

        opened.harness.server.down = failedAnswer(const Unreachable());
        await _wait(tester, opened, const Duration(minutes: 5));
        expect(find.text('Read 5 minutes ago'), findsOneWidget);
      });

      testWidgets('shows the server wait with the age it was read at', (
        tester,
      ) async {
        final opened = await _open(tester, version: version);
        final wait = switch (version) {
          '1.5.0' => 'in 9 minutes',
          _ => 'in 12 hours',
        };

        expect(find.text('Tries again $wait'), findsOneWidget);

        opened.harness.server.down = failedAnswer(const Unreachable());
        await _wait(tester, opened, const Duration(minutes: 3));

        expect(find.text('Tries again $wait'), findsNothing);
        expect(
          find.text('Tries again $wait, as read 3 minutes ago'),
          findsOneWidget,
        );
        expect(find.text('Throttled'), findsOneWidget);
        expect(find.byIcon(Icons.timer_outlined), findsOneWidget);
      });
    });
  }

  testWidgets('reads again about every 60 seconds, one request at a time', (
    tester,
  ) async {
    final opened = await _open(tester);
    expect(opened.reads, 1);

    await _wait(tester, opened, const Duration(seconds: 59));
    expect(opened.reads, 1);

    await _wait(tester, opened, const Duration(seconds: 1));
    expect(opened.reads, 2);

    await _wait(tester, opened, const Duration(seconds: 60));
    expect(opened.reads, 3);
    expect(find.text('Read just now'), findsOneWidget);
  });

  testWidgets('a pull joins a read that is running', (tester) async {
    final server = _Gated(latest)
      ..routes['GET providers'] = jsonAnswer(fixture('providers'));
    final opened = await _open(tester, server: server);

    server.gate = Completer<void>();
    await tester.tap(find.byTooltip('Refresh'));
    await tester.tap(find.byTooltip('Refresh'));
    await _wait(tester, opened, const Duration(seconds: 90));
    expect(server.running, 1);

    server.gate!.complete();
    await tester.pumpAndSettle();
    expect(opened.reads, 2);
    expect(server.widest, 1);
  });

  testWidgets('makes no request while a page covers it, reads on return', (
    tester,
  ) async {
    final opened = await _open(tester);

    unawaited(opened.router.push(_main));
    await tester.pumpAndSettle();
    final before = opened.reads;

    await _wait(tester, opened, const Duration(minutes: 10));
    expect(opened.reads, before);

    opened.router.pop();
    await tester.pumpAndSettle();

    expect(opened.reads, before + 1);
    expect(find.text('Read just now'), findsOneWidget);
  });

  testWidgets('makes no request in the background, reads at once on return', (
    tester,
  ) async {
    final opened = await _open(tester);

    _background(tester);
    await _wait(tester, opened, const Duration(minutes: 10));
    expect(opened.reads, 1);

    _foreground(tester);
    await _wait(tester, opened, const Duration(seconds: 1));

    expect(opened.reads, 2);
    expect(find.text('Read just now'), findsOneWidget);
  });

  testWidgets('a provider turning from Good to Throttled shows at the next '
      'read', (tester) async {
    final records = (fixture('providers')['data']! as List<Object?>)
        .cast<Map<String, Object?>>();
    final good = records.firstWhere((r) => r['status'] == 'Good');
    final before = [
      for (final record in records)
        record['status'] == 'Good'
            ? record
            : {...record, 'status': good['status'], 'retry': good['retry']},
    ];
    final server = _server(latest, {'data': before});
    final opened = await _open(tester, server: server);

    expect(find.text('Throttled'), findsNothing);
    expect(find.text('Good'), findsNWidgets(3));

    server.routes['GET providers'] = jsonAnswer(fixture('providers'));
    await _wait(tester, opened, const Duration(seconds: 60));

    expect(find.text('Throttled'), findsOneWidget);
    expect(find.text('Good'), findsNWidgets(2));
    expect(find.text('Tries again in 12 hours'), findsOneWidget);
    expect(find.text('Read just now'), findsOneWidget);
  });

  testWidgets('a failed read keeps the list, the age of the good read and '
      'Retry', (tester) async {
    final server = _server(latest);
    final opened = await _open(tester, server: server);

    server.down = failedAnswer(const Unreachable());
    await _wait(tester, opened, const Duration(seconds: 60));

    expect(opened.reads, 2);
    expect(find.text('subf2m'), findsOneWidget);
    expect(find.text('Throttled'), findsOneWidget);
    expect(find.text('Read 1 minute ago'), findsOneWidget);
    expect(
      find.text('Tries again in 12 hours, as read 1 minute ago'),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);

    server.down = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Read just now'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('says the age first and once to a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    final opened = await _open(tester);

    final label =
        'Read just now. '
        'Read only. Resetting throttled providers is done in Bazarr.';
    expect(find.bySemanticsLabel(label), findsOneWidget);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel(label))
          .getSemanticsData()
          .hasFlag(SemanticsFlag.isLiveRegion),
      isFalse,
    );

    opened.harness.server.down = failedAnswer(const Unreachable());
    await _wait(tester, opened, const Duration(minutes: 3));
    expect(
      find.bySemanticsLabel(
        'Throttled. subf2m. Reason: ConfigurationError. '
        'Tries again in 12 hours, as read 3 minutes ago',
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  for (final look in _Look.values) {
    for (var step = 4; step <= 12; step++) {
      final scale = step / 4;
      testWidgets('fits ${scale}x text on 320 dp with an old read, '
          '${look.name}', (tester) async {
        final records = (fixture('providers')['data']! as List<Object?>)
            .cast<Map<String, Object?>>();
        final wire = [
          for (final record in records) {...record},
        ];
        wire.first['name'] = List.filled(
          10,
          'Extraordinarylongprovider',
        ).join(' ');
        final semantics = tester.ensureSemantics();
        final opened = await _open(
          tester,
          server: _server(latest, {'data': wire}),
          size: const Size(320, 640),
          textScale: scale,
          look: look,
        );

        opened.harness.server.down = failedAnswer(const Unreachable());
        await _wait(tester, opened, const Duration(hours: 3));

        expect(find.text('Read 3 hours ago'), findsOneWidget);
        expect(tester.takeException(), isNull);
        expectTextFits(find.text('Read 3 hours ago'));
        await tester.scrollUntilVisible(
          find.text(wire.first['name']! as String),
          300,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expectTextFits(
          find.descendant(
            of: find.byType(StateAccent),
            matching: find.byType(RichText),
          ),
        );
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      });
    }
  }
}

library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/home/service_tiles.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart';

final _noon = DateTime(2026, 11, 26, 12);

class _Server implements LibraryCommands {
  _Server(this.value);

  int value;
  var reads = 0;

  @override
  ServiceResult<int> missingCount() async {
    reads++;
    return Ok(value);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Module extends FakeModule {
  _Module(super.id, this.server)
    : super(offers: const {CapabilityKind.command});

  final _Server server;

  @override
  T? capability<T extends Capability>(InstanceContext context) =>
      (T == CommandProvider ? server : null) as T?;
}

class _Harness {
  _Harness._(this.app, this.servers, this.ids);

  final TestApp app;
  final Map<String, _Server> servers;
  final Map<String, String> ids;

  static const names = ['sonarr', 'radarr', 'lidarr', 'readarr'];

  static Future<_Harness> start(
    WidgetTester tester, {
    Size size = const Size(400, 2400),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final counts = {'sonarr': 12, 'radarr': 0, 'lidarr': 3, 'readarr': 7};
    final servers = {for (final name in names) name: _Server(counts[name]!)};
    final modules = [for (final name in names) _Module(name, servers[name]!)];
    final app = await TestApp.start(tester, modules: modules);
    final ids = {
      for (final module in modules)
        module.id: await app.add(module, 'Home ${module.id}'),
    };
    return _Harness._(app, servers, ids);
  }

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1,
    bool trueBlack = false,
  }) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: Consumer(
              builder: (context, ref, _) {
                final instances = [
                  for (final active
                      in ref.watch(scopeProvider)?.instances ??
                          const <ActiveInstance>[])
                    active.instance,
                ];
                return ServiceTiles(instances: instances);
              },
            ),
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appServicesProvider.overrideWithValue(app.services),
          clockProvider.overrideWithValue(() => _noon),
        ],
        retry: (_, _) => null,
        child: MaterialApp.router(
          routerConfig: router,
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: trueBlack),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    );
    await settle(tester);
    await tester.pumpAndSettle();
  }

  Future<void> stop(WidgetTester tester) => app.stop(tester);
}

void main() {
  testWidgets('no tile shows a count of what is missing', (tester) async {
    final harness = await _Harness.start(tester);
    await harness.pump(tester);

    for (final name in _Harness.names) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey(harness.ids[name]!)),
          matching: find.textContaining('issing'),
        ),
        findsNothing,
        reason: name,
      );
    }
    expect(find.text('12 missing'), findsNothing);
    expect(find.text('Missing: loading'), findsNothing);
    expect(find.byIcon(Icons.error_outline), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('the tiles ask the server nothing for a missing count', (
    tester,
  ) async {
    final harness = await _Harness.start(tester);
    await harness.pump(tester);

    await tester.pump(const Duration(minutes: 30));
    await tester.drag(find.byType(ListView).first, const Offset(0, 400));
    await tester.pumpAndSettle();
    for (final name in _Harness.names) {
      expect(harness.servers[name]!.reads, 0, reason: name);
    }
    await harness.stop(tester);
  });

  for (final scale in [2.0, 3.0]) {
    for (final trueBlack in [false, true]) {
      testWidgets('is accessible at 320 dp and ${(scale * 100).round()}% text'
          '${trueBlack ? ', true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = await _Harness.start(
          tester,
          size: const Size(320, 640),
        );
        await harness.pump(tester, textScale: scale, trueBlack: trueBlack);

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, pages: 200);
        semantics.dispose();
        await harness.stop(tester);
      });
    }
  }
}

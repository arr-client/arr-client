library;

import 'dart:async';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/home/service_tiles.dart';
import 'package:arr_client/features/home/service_tiles_data.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart';
import '../../text_fits.dart';

final _noon = DateTime(2026, 11, 26, 12);

class _Server implements LibraryCommands {
  _Server(this.value);

  int value;
  ServiceFailure? failure;
  Completer<void>? gate;
  var reads = 0;

  @override
  ServiceResult<int> missingCount() async {
    reads++;
    await gate?.future;
    final failed = failure;
    return failed == null ? Ok(value) : Err(failed);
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
  List<ServiceTileInfo> info = const [];

  static const names = ['sonarr', 'radarr', 'lidarr', 'readarr'];

  static Future<_Harness> start(
    WidgetTester tester, {
    Size size = const Size(400, 2400),
    Map<String, int> counts = const {
      'sonarr': 12,
      'radarr': 0,
      'lidarr': 3,
      'readarr': 7,
    },
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final servers = {
      for (final name in names) name: _Server(counts[name] ?? 0),
    };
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
    ThemeMode mode = ThemeMode.system,
  }) async {
    final harness = this;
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
                harness.info = serviceTiles(ref, instances);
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
          themeMode: mode,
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

  ServiceTileInfo tile(String name) =>
      info.firstWhere((tile) => tile.instance.id == ids[name]);

  int? missingOf(String name) =>
      tile(name).counters
          .where((counter) => counter.kind == TileCounterKind.missing)
          .map((counter) => counter.count)
          .firstOrNull;

  bool hasMissing(String name) =>
      tile(name).counters
          .any((counter) => counter.kind == TileCounterKind.missing);

  Finder tileOf(String name) => find.byKey(ValueKey(ids[name]!));

  Future<void> stop(WidgetTester tester) => app.stop(tester);
}

void main() {
  testWidgets('tile data holds the count only while it is above zero', (
    tester,
  ) async {
    final harness = await _Harness.start(tester);
    await harness.pump(tester);

    expect(harness.missingOf('sonarr'), 12);
    expect(harness.missingOf('lidarr'), 3);
    expect(harness.missingOf('readarr'), 7);
    expect(harness.hasMissing('radarr'), isFalse);
    await harness.stop(tester);
  });

  testWidgets('each tile shows its own count in red with an icon and words', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(tester);
    await harness.pump(tester);

    expect(
      find.descendant(
        of: harness.tileOf('sonarr'),
        matching: find.text('12 missing'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: harness.tileOf('lidarr'),
        matching: find.text('3 missing'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: harness.tileOf('readarr'),
        matching: find.text('7 missing'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: harness.tileOf('radarr'),
        matching: find.textContaining('missing'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: harness.tileOf('sonarr'),
        matching: find.byIcon(ItemState.missing.stateIcon),
      ),
      findsOneWidget,
    );
    final context = tester.element(harness.tileOf('sonarr'));
    final red = ItemStateColors.ofContext(context).missing;
    final pill = tester.widget<DecoratedBox>(
      find
          .ancestor(
            of: find.text('12 missing'),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect((pill.decoration as BoxDecoration).color, red.container);
    expect(
      find.bySemanticsLabel(RegExp(r'^sonarr, Home sonarr, .*, 12 missing$')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^readarr, Home readarr, .*, 7 missing$')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^radarr, Home radarr, [^,]*$')),
      findsOneWidget,
    );
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('the chip is at least 48 dp tall', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(1400, 2400));
    await harness.pump(tester);

    final pill = find
        .ancestor(
          of: find.text('12 missing'),
          matching: find.byType(DecoratedBox),
        )
        .first;
    expect(tester.getSize(pill).height, greaterThanOrEqualTo(48));
    await harness.stop(tester);
  });

  testWidgets('says loading until read and a screen reader skips it', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(tester);
    harness.servers['sonarr']!.gate = Completer<void>();
    await harness.pump(tester);

    expect(
      find.descendant(
        of: harness.tileOf('sonarr'),
        matching: find.text('Missing: loading'),
      ),
      findsOneWidget,
    );
    expect(harness.missingOf('sonarr'), isNull);
    expect(harness.hasMissing('sonarr'), isTrue);
    expect(
      find.bySemanticsLabel(RegExp(r'^sonarr, Home sonarr, [^,]*$')),
      findsOneWidget,
    );
    expect(find.text('7 missing'), findsOneWidget);
    harness.servers['sonarr']!.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('12 missing'), findsOneWidget);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('a failed read shows no count and no error on the tile', (
    tester,
  ) async {
    final harness = await _Harness.start(tester);
    harness.servers['sonarr']!.failure = const Unreachable();
    await harness.pump(tester);

    expect(harness.hasMissing('sonarr'), isFalse);
    expect(
      find.descendant(
        of: harness.tileOf('sonarr'),
        matching: find.textContaining('issing'),
      ),
      findsNothing,
    );
    expect(find.text('Problem'), findsNothing);
    expect(find.text('12 missing'), findsNothing);
    expect(find.text('7 missing'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('a service that never answers does not hold up the others', (
    tester,
  ) async {
    final harness = await _Harness.start(tester);
    harness.servers['radarr']!.gate = Completer<void>();
    harness.servers['lidarr']!.gate = Completer<void>();
    await harness.pump(tester);

    expect(find.text('12 missing'), findsOneWidget);
    expect(find.text('7 missing'), findsOneWidget);
    expect(find.text('Missing: loading'), findsNWidgets(2));
    harness.servers['radarr']!.gate!.complete();
    harness.servers['lidarr']!.gate!.complete();
    await tester.pumpAndSettle();
    await harness.stop(tester);
  });

  testWidgets('one read per instance, again only on pull-down', (tester) async {
    final harness = await _Harness.start(tester);
    await harness.pump(tester);

    for (final name in _Harness.names) {
      expect(harness.servers[name]!.reads, 1, reason: name);
    }
    await tester.pump(const Duration(minutes: 30));
    await tester.pumpAndSettle();
    for (final name in _Harness.names) {
      expect(harness.servers[name]!.reads, 1, reason: name);
    }
    harness.servers['sonarr']!.value = 5;
    await tester.drag(find.byType(ListView).first, const Offset(0, 400));
    await tester.pumpAndSettle();
    for (final name in _Harness.names) {
      expect(harness.servers[name]!.reads, 2, reason: name);
    }
    expect(find.text('5 missing'), findsOneWidget);
    expect(find.text('12 missing'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('wraps at 300% text on a small phone', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(320, 4000));
    await harness.pump(tester, textScale: 3);

    expectTextFits(find.text('12 missing'));
    expect(tester.takeException(), isNull);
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

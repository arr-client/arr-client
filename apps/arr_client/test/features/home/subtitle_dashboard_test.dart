library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/home/service_page.dart';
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
import '../../text_fits.dart';

final _noon = DateTime(2026, 11, 26, 12);

class _Server implements SubtitleOverview {
  var summaryValue = const SubtitleSummary(
    wantedMovies: 3,
    wantedEpisodes: 12,
    companions: SubtitleCompanions(
      sonarrVersion: '4.0.20.3014',
      radarrVersion: '7.0.3.10918',
    ),
  );
  ServiceFailure? failure;
  var reads = 0;

  @override
  ServiceResult<SubtitleSummary> summary() async {
    reads++;
    final failed = failure;
    return failed == null ? Ok(summaryValue) : Err(failed);
  }

  @override
  ModuleRoute tabRoute(SubtitleEntryTab tab) => ModuleRoute(
    instanceId: 'i',
    path: 'bazarr/subtitles',
    query: {'tab': tab.name},
  );

  @override
  ModuleRoute providersRoute() =>
      const ModuleRoute(instanceId: 'i', path: 'bazarr/subtitles/providers');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Health implements HealthProvider {
  var issues = <HealthIssue>[];

  @override
  bool get providesDiskSpace => false;

  @override
  ServiceResult<List<HealthIssue>> health() async => Ok(issues);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Module extends FakeModule {
  _Module(this.server, this.health)
    : super(
        'bazarr',
        offers: const {CapabilityKind.subtitle, CapabilityKind.health},
        category: ModuleCategory.subtitles,
      );

  final _Server server;
  final _Health health;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (SubtitleProvider) => server,
      const (HealthProvider) => health,
      _ => null,
    };
    return found as T?;
  }
}

class _Harness {
  _Harness._(this.app, this.server, this.health, this.id, this.tiles);

  final TestApp app;
  final _Server server;
  final _Health health;
  final String id;
  final bool tiles;

  static Future<_Harness> start(
    WidgetTester tester, {
    required Size size,
    bool tiles = false,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = _Server();
    final health = _Health();
    final module = _Module(server, health);
    final app = await TestApp.start(tester, modules: [module]);
    final id = await app.add(module, 'Subs');
    return _Harness._(app, server, health, id, tiles);
  }

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1,
    bool trueBlack = false,
    ThemeMode mode = ThemeMode.system,
    void Function(String location)? onOpen,
  }) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => tiles
              ? Scaffold(
                  body: Consumer(
                    builder: (context, ref, _) => ServiceTiles(
                      instances: [
                        for (final active
                            in ref.watch(scopeProvider)?.instances ??
                                const <ActiveInstance>[])
                          active.instance,
                      ],
                    ),
                  ),
                )
              : ServicePage(instanceId: id),
        ),
        GoRoute(
          path: '/instances/:id/:path(.*)',
          builder: (context, state) {
            onOpen?.call(state.uri.toString());
            return ServicePage(instanceId: id);
          },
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

  Future<void> stop(WidgetTester tester) => app.stop(tester);
}

void main() {
  testWidgets('the page counts what lacks subtitles and names the servers', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    await harness.pump(tester);

    expect(find.text('Subtitles'), findsWidgets);
    expect(
      find.bySemanticsLabel(RegExp(r'^3\s+Movies without subtitles')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^12\s+Episodes without subtitles')),
      findsOneWidget,
    );
    expect(find.text('Sonarr 4.0.20.3014'), findsOneWidget);
    expect(find.text('Radarr 7.0.3.10918'), findsOneWidget);
    expect(find.byIcon(Icons.link), findsNWidgets(2));
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('a server Bazarr cannot reach reads as not connected', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.summaryValue = const SubtitleSummary(
      wantedMovies: 0,
      wantedEpisodes: 0,
      companions: SubtitleCompanions(radarrVersion: '7.0.3.10918'),
    );
    await harness.pump(tester);

    expect(find.text('Sonarr not connected'), findsOneWidget);
    expect(find.text('Radarr 7.0.3.10918'), findsOneWidget);
    expect(find.byIcon(Icons.link_off), findsOneWidget);
    expect(find.byIcon(Icons.link), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('leaves out a count or the versions that could not be read', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.summaryValue = const SubtitleSummary(wantedEpisodes: 5);
    await harness.pump(tester);

    expect(find.text('Movies without subtitles'), findsNothing);
    expect(find.text('Episodes without subtitles'), findsOneWidget);
    expect(find.textContaining('Sonarr'), findsNothing);
    expect(find.textContaining('Radarr'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('opening the page reads the summary once', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    await harness.pump(tester);

    expect(harness.server.reads, 1);
    await harness.stop(tester);
  });

  testWidgets('shows no count that could not be read, and offers a retry', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.failure = const Unreachable();
    await harness.pump(tester);

    expect(find.text('Movies without subtitles'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('keeps the last counts with their age when a read fails', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    await harness.pump(tester);
    harness.server.failure = const Unreachable();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
    await tester.pumpAndSettle();

    expect(find.text('Movies without subtitles'), findsOneWidget);
    expect(find.textContaining('Saved data from'), findsWidgets);
    await harness.stop(tester);
  });

  testWidgets('shows what Bazarr reports as a problem, as plain text', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.health.issues = const [
      HealthIssue(
        source: 'Missing languages profile',
        level: HealthLevel.warning,
        message: 'Create a profile <b>now</b>',
      ),
    ];
    await harness.pump(tester);

    expect(find.textContaining('Create a profile <b>now</b>'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('the shortcuts open Wanted, History, Browse and the providers', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    final opened = <String>[];
    await harness.pump(tester, onOpen: opened.add);

    for (final (label, location) in [
      ('Wanted subtitles', '/instances/i/bazarr/subtitles?tab=wanted'),
      ('Subtitle history', '/instances/i/bazarr/subtitles?tab=history'),
      ('Browse subtitles', '/instances/i/bazarr/subtitles?tab=browse'),
      ('Subtitle providers', '/instances/i/bazarr/subtitles/providers'),
    ]) {
      await tester.ensureVisible(find.byKey(ValueKey(label)));
      await tester.tap(find.byKey(ValueKey(label)));
      await tester.pumpAndSettle();
      expect(opened.last, location);
      await harness.pump(tester, onOpen: opened.add);
    }
    await harness.stop(tester);
  });

  testWidgets('the Home tile shows the same counts in words with icons', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1200),
      tiles: true,
    );
    await harness.pump(tester);

    expect(find.text('3 movies without subtitles'), findsOneWidget);
    expect(find.text('12 episodes without subtitles'), findsOneWidget);
    expect(find.byIcon(Icons.subtitles_off_outlined), findsNWidgets(2));
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^bazarr, Subs, Connected, 3 movies without subtitles, '
          r'12 episodes without subtitles$',
        ),
      ),
      findsOneWidget,
    );
    expect(harness.server.reads, 1);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('the Home tile says so when nothing lacks subtitles', (
    tester,
  ) async {
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1200),
      tiles: true,
    );
    harness.server.summaryValue = const SubtitleSummary(
      wantedMovies: 0,
      wantedEpisodes: 0,
    );
    await harness.pump(tester);

    expect(find.text('No movies without subtitles'), findsOneWidget);
    expect(find.text('No episodes without subtitles'), findsOneWidget);
    expect(find.byIcon(Icons.subtitles_off_outlined), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('the Home tile turns amber for a health warning', (tester) async {
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1200),
      tiles: true,
    );
    harness.health.issues = const [
      HealthIssue(
        source: 'Sonarr',
        level: HealthLevel.warning,
        message: 'not reachable',
      ),
    ];
    await harness.pump(tester);

    expect(find.text('Warning'), findsOneWidget);
    expect(find.text('1 problem'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('the Home tile shows no count that could not be read', (
    tester,
  ) async {
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1200),
      tiles: true,
    );
    harness.server.failure = const Unreachable();
    await harness.pump(tester);

    expect(find.textContaining('without subtitles'), findsNothing);
    expect(find.text('Problem'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('wraps long text on a small phone at 300% text', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(320, 2400));
    await harness.pump(tester, textScale: 3);

    expectTextFits(find.text('Episodes without subtitles'));
    expectTextFits(find.text('Sonarr 4.0.20.3014'));
    expect(tester.takeException(), isNull);
    await harness.stop(tester);
  });

  for (final tiles in [false, true]) {
    for (final trueBlack in [false, true]) {
      testWidgets(
        'is accessible at 320 dp and 300% text, '
        '${tiles ? 'Home tile' : 'service page'}${trueBlack ? ', true black' : ''}',
        (tester) async {
          final semantics = tester.ensureSemantics();
          final harness = await _Harness.start(
            tester,
            size: const Size(320, 640),
            tiles: tiles,
          );
          await harness.pump(tester, textScale: 3, trueBlack: trueBlack);

          expect(tester.takeException(), isNull);
          await expectAccessibleThroughout(tester, pages: 200);
          semantics.dispose();
          await harness.stop(tester);
        },
      );
    }
  }
}

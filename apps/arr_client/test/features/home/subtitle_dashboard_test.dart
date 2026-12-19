library;

import 'dart:async';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/home/dashboard/subtitle_board_data.dart';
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

Color? _tileColour(WidgetTester tester, String key) {
  final box = tester.widget<DecoratedBox>(
    find
        .descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(DecoratedBox),
        )
        .first,
  );
  return (box.decoration as BoxDecoration).color;
}

class _Server implements SubtitleOverview {
  var summaryValue = const SubtitleSummary(
    wantedMovies: 3,
    wantedEpisodes: 12,
    companions: SubtitleCompanions(
      seriesVersion: '4.0.20.3014',
      movieVersion: '7.0.3.10918',
    ),
  );
  ServiceFailure? failure;
  var reads = 0;
  var providersValue = const SubtitleProviderCounts(
    active: 3,
    throttled: 0,
    failing: 0,
  );
  ServiceFailure? providersFailure;
  Completer<void>? providersGate;
  var providerReads = 0;

  @override
  ServiceResult<SubtitleProviderCounts> providerCounts() async {
    providerReads++;
    await providersGate?.future;
    final failed = providersFailure;
    return failed == null ? Ok(providersValue) : Err(failed);
  }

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
  DateTime clock = _noon;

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
    bool settleAll = true,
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
          clockProvider.overrideWithValue(() => clock),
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
    if (settleAll) await tester.pumpAndSettle();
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
      companions: SubtitleCompanions(movieVersion: '7.0.3.10918'),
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

  testWidgets('says all providers are active, and the tile opens them', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    final opened = <String>[];
    await harness.pump(tester, onOpen: opened.add);

    expect(find.text('Subtitle providers'), findsWidgets);
    expect(find.text('All 3 providers active'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline), findsWidgets);
    expect(find.text('Throttled'), findsNothing);
    expect(find.text('Not working'), findsNothing);
    expect(find.bySemanticsLabel('All 3 providers active'), findsOneWidget);
    expect(harness.server.providerReads, 1);
    await tester.ensureVisible(
      find.byKey(const ValueKey('providers-all-active')),
    );
    await tester.tap(find.byKey(const ValueKey('providers-all-active')));
    await tester.pumpAndSettle();
    expect(opened.last, '/instances/i/bazarr/subtitles/providers');
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('counts throttled providers in orange with a pause icon', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.providersValue = const SubtitleProviderCounts(
      active: 2,
      throttled: 3,
      failing: 0,
    );
    final opened = <String>[];
    await harness.pump(tester, onOpen: opened.add);

    expect(find.text('Throttled'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Not working'), findsNothing);
    expect(find.textContaining('All '), findsNothing);
    expect(find.byIcon(Icons.pause_circle_outline), findsOneWidget);
    final label = find.bySemanticsLabel('3 providers throttled');
    expect(label, findsOneWidget);
    expect(
      tester.getSemantics(label),
      isSemantics(label: '3 providers throttled', isButton: true),
    );
    final box = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byKey(const ValueKey('providers-throttled')),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect(
      (box.decoration as BoxDecoration).color,
      ItemState.needsAttention
          .tone(
            tester.element(find.byKey(const ValueKey('providers-throttled'))),
          )
          .container,
    );
    await tester.tap(find.byKey(const ValueKey('providers-throttled')));
    await tester.pumpAndSettle();
    expect(opened.last, '/instances/i/bazarr/subtitles/providers');
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('counts failing providers in red with an error icon', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.providersValue = const SubtitleProviderCounts(
      active: 1,
      throttled: 0,
      failing: 2,
    );
    await harness.pump(tester);

    expect(find.text('Not working'), findsOneWidget);
    expect(find.text('Throttled'), findsNothing);
    expect(find.byIcon(Icons.error_outline), findsWidgets);
    expect(find.bySemanticsLabel('2 providers not working'), findsOneWidget);
    expect(find.bySemanticsLabel('1 provider active'), findsOneWidget);
    expect(
      _tileColour(tester, 'providers-failing'),
      ItemState.missing
          .tone(tester.element(find.byKey(const ValueKey('providers-failing'))))
          .container,
    );
    expect(
      _tileColour(tester, 'providers-active'),
      ItemState.downloaded
          .tone(tester.element(find.byKey(const ValueKey('providers-active'))))
          .container,
    );
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('shows no green Active zero when every provider is bad', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.providersValue = const SubtitleProviderCounts(
      active: 0,
      throttled: 1,
      failing: 2,
    );
    await harness.pump(tester);

    expect(find.text('Active'), findsNothing);
    expect(find.byKey(const ValueKey('providers-active')), findsNothing);
    expect(find.text('Throttled'), findsOneWidget);
    expect(find.text('Not working'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('an old read of no providers does not say none are set up', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.providersValue = const SubtitleProviderCounts(
      active: 0,
      throttled: 0,
      failing: 0,
    );
    await harness.pump(tester);
    expect(find.text('No providers set up in Bazarr'), findsOneWidget);

    harness.clock = _noon.add(const Duration(minutes: 5));
    await tester.pump(const Duration(seconds: 31));

    expect(find.text('No providers set up in Bazarr'), findsNothing);
    expect(
      find.text('No providers were set up in Bazarr when last read'),
      findsOneWidget,
    );
    expect(find.text('Providers read 5 minutes ago'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('the Home tile drops its provider line when the read is old', (
    tester,
  ) async {
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1200),
      tiles: true,
    );
    harness.server.providersValue = const SubtitleProviderCounts(
      active: 1,
      throttled: 2,
      failing: 0,
    );
    await harness.pump(tester);
    expect(find.text('2 providers throttled'), findsOneWidget);

    harness.clock = _noon.add(const Duration(minutes: 2));
    await tester.pump(const Duration(seconds: 31));

    expect(find.textContaining('provider'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('the Home tile drops its provider line after a failed read', (
    tester,
  ) async {
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1200),
      tiles: true,
    );
    harness.server.providersValue = const SubtitleProviderCounts(
      active: 1,
      throttled: 2,
      failing: 0,
    );
    await harness.pump(tester);
    expect(find.text('2 providers throttled'), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ServiceTiles)),
    );
    harness.server.providersFailure = const Unreachable();
    await container
        .read(subtitleProvidersProvider(harness.id).notifier)
        .reload();
    await tester.pumpAndSettle();

    expect(find.textContaining('provider'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('names providers whose state is unknown, never as active', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.providersValue = const SubtitleProviderCounts(
      active: 2,
      throttled: 0,
      failing: 0,
      unknown: 1,
    );
    await harness.pump(tester);

    expect(find.text('Status unknown'), findsOneWidget);
    expect(find.textContaining('All '), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('says in orange that no providers are set up', (tester) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.providersValue = const SubtitleProviderCounts(
      active: 0,
      throttled: 0,
      failing: 0,
    );
    await harness.pump(tester);

    expect(find.text('No providers set up in Bazarr'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_outlined), findsOneWidget);
    expect(find.textContaining('All '), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('a failed provider read keeps the wanted counts and retries', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.providersFailure = const Unreachable();
    await harness.pump(tester);

    expect(find.text('Movies without subtitles'), findsOneWidget);
    expect(find.text('Episodes without subtitles'), findsOneWidget);
    expect(
      find.textContaining('Providers could not be read: '),
      findsOneWidget,
    );
    expect(find.textContaining('All '), findsNothing);
    expect(find.text('Active'), findsNothing);
    harness.server.providersFailure = null;
    await tester.ensureVisible(find.text('Retry'));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(harness.server.providerReads, 2);
    expect(find.text('All 3 providers active'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('the wanted counts arrive while the providers are still read', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.providersGate = Completer<void>();
    await harness.pump(tester, settleAll: false);

    expect(find.text('Movies without subtitles'), findsOneWidget);
    expect(find.text('Subtitle providers'), findsWidgets);
    expect(find.text('Active'), findsNothing);
    expect(find.textContaining('All '), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    harness.server.providersGate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('All 3 providers active'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('shows the age of providers read over a minute ago', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    await harness.pump(tester);
    expect(find.textContaining('Providers read'), findsNothing);
    expect(find.text('All 3 providers active'), findsOneWidget);

    harness.clock = _noon.add(const Duration(minutes: 5));
    await tester.pump(const Duration(seconds: 31));

    expect(find.text('Providers read 5 minutes ago'), findsOneWidget);
    expect(find.text('All 3 providers active'), findsNothing);
    expect(find.text('Active'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('keeps the last provider counts with their age on a failure', (
    tester,
  ) async {
    final harness = await _Harness.start(tester, size: const Size(400, 2400));
    harness.server.providersValue = const SubtitleProviderCounts(
      active: 2,
      throttled: 1,
      failing: 0,
    );
    await harness.pump(tester);
    harness.server.providersFailure = const Unreachable();
    harness.clock = _noon.add(const Duration(minutes: 2));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
    await tester.pumpAndSettle();

    expect(find.text('Throttled'), findsOneWidget);
    expect(find.textContaining('Saved data from'), findsWidgets);
    expect(find.textContaining('All '), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('the Home tile says nothing about providers that all work', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1200),
      tiles: true,
    );
    await harness.pump(tester);

    expect(find.textContaining('provider'), findsNothing);
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^bazarr, Subs, Connected, 3 movies without subtitles, '
          r'12 episodes without subtitles$',
        ),
      ),
      findsOneWidget,
    );
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('the Home tile has one line for throttled or failing providers', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1200),
      tiles: true,
    );
    harness.server.providersValue = const SubtitleProviderCounts(
      active: 1,
      throttled: 3,
      failing: 1,
    );
    await harness.pump(tester);

    expect(find.text('3 providers throttled'), findsOneWidget);
    expect(find.text('1 provider not working'), findsOneWidget);
    expect(find.byIcon(Icons.pause_circle_outline), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsWidgets);
    expect(
      find.bySemanticsLabel(
        RegExp(r'1 provider not working, 3 providers throttled$'),
      ),
      findsOneWidget,
    );
    expect(harness.server.providerReads, 1);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('the Home tile shows no provider line for a failed read', (
    tester,
  ) async {
    final harness = await _Harness.start(
      tester,
      size: const Size(400, 1200),
      tiles: true,
    );
    harness.server.providersFailure = const Unreachable();
    await harness.pump(tester);

    expect(find.textContaining('provider'), findsNothing);
    expect(find.text('3 movies without subtitles'), findsOneWidget);
    await harness.stop(tester);
  });

  for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
    testWidgets(
      'the providers row is accessible at 320 dp and ${scale * 100}% text',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = await _Harness.start(
          tester,
          size: const Size(320, 640),
        );
        harness.server.providersValue = const SubtitleProviderCounts(
          active: 1,
          throttled: 2,
          failing: 3,
          unknown: 1,
        );
        await harness.pump(tester, textScale: scale);

        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('providers-failing')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expectTextFits(find.text('Not working'));
        await expectAccessibleThroughout(tester, pages: 200);
        semantics.dispose();
        await harness.stop(tester);
      },
    );
  }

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

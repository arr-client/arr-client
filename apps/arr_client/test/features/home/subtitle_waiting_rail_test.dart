library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/home/dashboard/subtitle_waiting_rail.dart';
import 'package:arr_client/features/home/service_page.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart';
import '../../text_fits.dart';
import 'support.dart' show ArtworkSpy;

final _noon = DateTime(2026, 11, 26, 12);

const _heading = 'Waiting for subtitles';

final _picture = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

MediaImage _seriesPoster(int id) => MediaImage(
  type: MediaImageType.poster,
  instancePath: 'images/series/MediaCover/$id/poster-250.jpg',
  refusalIsLocal: true,
);

MediaImage _moviePoster(int id) => MediaImage(
  type: MediaImageType.poster,
  instancePath: 'images/movies/MediaCover/$id/poster-500.jpg',
  refusalIsLocal: true,
);

SubtitleWaiting _show(
  int id,
  String title, {
  int count = 3,
  bool atLeast = false,
  List<String> languages = const ['Swedish'],
  bool poster = true,
}) => SubtitleWaiting(
  media: SubtitleMedia.series(id),
  title: title,
  count: count,
  atLeast: atLeast,
  languages: [
    for (final (index, name) in languages.indexed)
      SubtitleLanguage(code: 'l$index', name: name),
  ],
  poster: poster ? _seriesPoster(id) : null,
);

SubtitleWaiting _film(
  int id,
  String title, {
  List<String> languages = const ['Swedish'],
  bool poster = true,
}) => SubtitleWaiting(
  media: SubtitleMedia.movie(id),
  title: title,
  count: 1,
  languages: [
    for (final (index, name) in languages.indexed)
      SubtitleLanguage(code: 'l$index', name: name),
  ],
  poster: poster ? _moviePoster(id) : null,
);

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

class _Server implements SubtitleOverview {
  var waitingValue = <SubtitleWaiting>[
    _show(1, 'Night Harbour'),
    _film(2, 'Paper Moon'),
  ];
  var waitingPartial = false;
  ServiceFailure? waitingFailure;
  Completer<void>? waitingGate;
  var waitingReads = 0;
  ServiceFailure? summaryFailure;
  var summaryReads = 0;

  @override
  ServiceResult<SubtitleWaitingRead> waiting() async {
    waitingReads++;
    await waitingGate?.future;
    final failed = waitingFailure;
    return failed == null
        ? Ok(
            SubtitleWaitingRead(entries: waitingValue, partial: waitingPartial),
          )
        : Err(failed);
  }

  @override
  ServiceResult<SubtitleSummary> summary() async {
    summaryReads++;
    final failed = summaryFailure;
    return failed == null
        ? const Ok(SubtitleSummary(wantedMovies: 3, wantedEpisodes: 12))
        : Err(failed);
  }

  @override
  ServiceResult<SubtitleProviderCounts> providerCounts() async =>
      const Ok(SubtitleProviderCounts(active: 3, throttled: 0, failing: 0));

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
  ModuleRoute detailRoute(SubtitleMedia media) => ModuleRoute(
    instanceId: 'i',
    path: switch (media.kind) {
      SubtitleKind.movie => 'bazarr/subtitles/movies/${media.radarrId}',
      _ => 'bazarr/subtitles/series/${media.seriesId}',
    },
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Health implements HealthProvider {
  @override
  bool get providesDiskSpace => false;

  @override
  ServiceResult<List<HealthIssue>> health() async => const Ok([]);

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
  _Harness._(this.app, this.server, this.id, this.spy);

  final TestApp app;
  final _Server server;
  final String id;
  final ArtworkSpy spy;
  final opened = <String>[];

  static Future<_Harness> start(
    WidgetTester tester, {
    required Size size,
    void Function(_Server server)? arrange,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = _Server();
    arrange?.call(server);
    final module = _Module(server, _Health());
    final app = await TestApp.start(tester, modules: [module]);
    final id = await app.add(module, 'Subs');
    return _Harness._(
      app,
      server,
      id,
      ArtworkSpy(serve: (image) => MemoryImage(_picture)),
    );
  }

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1,
    bool trueBlack = false,
    ThemeMode mode = ThemeMode.system,
    bool rtl = false,
    bool settleAll = true,
  }) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => ServicePage(instanceId: id),
        ),
        GoRoute(
          path: '/instances/:id/:path(.*)',
          builder: (context, state) {
            opened.add(state.uri.toString());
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
          spy.override,
        ],
        retry: (_, _) => null,
        child: MaterialApp.router(
          routerConfig: router,
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: trueBlack),
          themeMode: mode,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    if (settleAll) await tester.pumpAndSettle();
  }

  Future<void> stop(WidgetTester tester) => app.stop(tester);
}

Finder _rail() => find.byType(PosterRail);

Finder _cards() => find.descendant(
  of: find.byType(SubtitleWaitingRail),
  matching: find.byType(PosterCard),
);

Finder _card(String title) => find.byWidgetPredicate(
  (widget) => widget is PosterCard && widget.title == title,
);

List<String> _titlesLeftToRight(WidgetTester tester) {
  final cards = _cards().evaluate().map((e) => e.widget as PosterCard).toList();
  final placed = [
    for (final card in cards)
      (card.title, tester.getTopLeft(find.byWidget(card)).dx),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final (title, _) in placed) title];
}

Future<_Harness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 2400),
  void Function(_Server server)? arrange,
  double textScale = 1,
  bool trueBlack = false,
  bool rtl = false,
  bool settleAll = true,
}) async {
  final harness = await _Harness.start(tester, size: size, arrange: arrange);
  await harness.pump(
    tester,
    textScale: textScale,
    trueBlack: trueBlack,
    rtl: rtl,
    settleAll: settleAll,
  );
  return harness;
}

void main() {
  testWidgets('the page opens on a poster rail of what waits for subtitles', (
    tester,
  ) async {
    final harness = await _open(tester);

    expect(find.text(_heading), findsOneWidget);
    expect(_rail(), findsOneWidget);
    expect(_cards(), findsNWidgets(2));
    expect(_card('Night Harbour'), findsOneWidget);
    expect(_card('Paper Moon'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('the rail sits above the count tiles and the providers', (
    tester,
  ) async {
    final harness = await _open(tester);

    final rail = tester.getTopLeft(_rail()).dy;
    expect(find.text('Movies without subtitles'), findsOneWidget);
    expect(find.text('Episodes without subtitles'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Movies without subtitles')).dy,
      greaterThan(rail),
    );
    expect(
      tester.getTopLeft(find.text('Episodes without subtitles')).dy,
      greaterThan(rail),
    );
    expect(
      tester.getTopLeft(find.text('Subtitle providers').first).dy,
      greaterThan(rail),
    );
    await harness.stop(tester);
  });

  testWidgets('a show with several episodes is one poster with its count', (
    tester,
  ) async {
    final harness = await _open(
      tester,
      arrange: (server) => server.waitingValue = [
        _show(1, 'Night Harbour', count: 3),
        _show(2, 'Glass Orchard', count: 1),
      ],
    );

    expect(_cards(), findsNWidgets(2));
    expect(find.text('3 episodes, Swedish'), findsOneWidget);
    expect(find.text('1 episode, Swedish'), findsOneWidget);
    expect(_card('Night Harbour'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('a count that may be higher says at least', (tester) async {
    final harness = await _open(
      tester,
      arrange: (server) => server.waitingValue = [
        _show(1, 'Night Harbour', count: 200, atLeast: true),
      ],
    );

    expect(find.text('At least 200 episodes, Swedish'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('a film says only the languages it lacks', (tester) async {
    final harness = await _open(
      tester,
      arrange: (server) => server.waitingValue = [
        _film(2, 'Paper Moon', languages: ['Swedish', 'Danish']),
      ],
    );

    expect(find.text('Swedish, Danish'), findsOneWidget);
    expect(find.textContaining('episode'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('keeps the order the server gave', (tester) async {
    final harness = await _open(
      tester,
      size: const Size(1200, 2400),
      arrange: (server) => server.waitingValue = [
        _show(1, 'Alpha'),
        _film(2, 'Bravo'),
        _show(3, 'Charlie'),
        _film(4, 'Delta'),
      ],
    );

    expect(_titlesLeftToRight(tester), ['Alpha', 'Bravo', 'Charlie', 'Delta']);
    await harness.stop(tester);
  });

  testWidgets('shows at most twelve posters', (tester) async {
    final harness = await _open(
      tester,
      arrange: (server) => server.waitingValue = [
        for (var id = 1; id <= 15; id++) _show(id, 'Show $id'),
      ],
    );

    final rail = tester.widget<PosterRail>(_rail());
    expect(rail.itemCount, 12);
    expect(waitingRailLimit, 12);
    await tester.drag(
      find.descendant(of: _rail(), matching: find.byType(ListView)),
      const Offset(-20000, 0),
    );
    await tester.pumpAndSettle();
    expect(_card('Show 12'), findsOneWidget);
    expect(_card('Show 13'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('twelve posters are all shown, none dropped', (tester) async {
    final harness = await _open(
      tester,
      arrange: (server) => server.waitingValue = [
        for (var id = 1; id <= 12; id++) _show(id, 'Show $id'),
      ],
    );

    expect(tester.widget<PosterRail>(_rail()).itemCount, 12);
    await harness.stop(tester);
  });

  testWidgets('every poster carries the red Missing subtitles chip', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _open(tester);

    for (final card in _cards().evaluate().map((e) => e.widget as PosterCard)) {
      final chip = card.chip!;
      expect(chip.label, 'Missing subtitles');
      expect(chip.icon, Icons.error_outline);
      expect(chip.color, ItemStateColors.dark.of(ItemState.missing).accent);
    }
    expect(
      find.descendant(of: _cards(), matching: find.text('Missing subtitles')),
      findsNWidgets(2),
    );
    expect(
      find.descendant(of: _cards(), matching: find.byIcon(Icons.error_outline)),
      findsNWidgets(2),
    );
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('a poster opens the title screen of its show or film', (
    tester,
  ) async {
    final harness = await _open(tester);

    await tester.tap(_card('Night Harbour'));
    await tester.pumpAndSettle();
    expect(harness.opened.last, '/instances/i/bazarr/subtitles/series/1');

    await harness.pump(tester);
    await tester.tap(_card('Paper Moon'));
    await tester.pumpAndSettle();
    expect(harness.opened.last, '/instances/i/bazarr/subtitles/movies/2');
    await harness.stop(tester);
  });

  testWidgets('See all opens the wanted board', (tester) async {
    final harness = await _open(tester);

    await tester.tap(find.text('See all'));
    await tester.pumpAndSettle();

    expect(harness.opened.last, '/instances/i/bazarr/subtitles?tab=wanted');
    await harness.stop(tester);
  });

  testWidgets('when nothing waits, a green line replaces the rail', (
    tester,
  ) async {
    final harness = await _open(
      tester,
      arrange: (server) => server.waitingValue = [],
    );

    expect(find.text('Everything has subtitles'), findsOneWidget);
    expect(find.text(_heading), findsNothing);
    expect(_rail(), findsNothing);
    expect(_cards(), findsNothing);
    final tone = ItemState.downloaded.tone(
      tester.element(find.text('Everything has subtitles')),
    );
    final box = tester.widget<DecoratedBox>(
      find
          .ancestor(
            of: find.text('Everything has subtitles'),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect((box.decoration as BoxDecoration).color, tone.container);
    expect(find.byIcon(ItemState.downloaded.stateIcon), findsWidgets);
    expect(find.text('Movies without subtitles'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('the counts stay when the rail is there', (tester) async {
    final harness = await _open(tester);

    expect(find.text('Movies without subtitles'), findsOneWidget);
    expect(find.text('Episodes without subtitles'), findsOneWidget);
    expect(find.text('3'), findsWidgets);
    expect(find.text('12'), findsWidgets);
    await harness.stop(tester);
  });

  testWidgets('shows a skeleton rail while the list is read', (tester) async {
    final harness = await _open(
      tester,
      settleAll: false,
      arrange: (server) => server.waitingGate = Completer<void>(),
    );

    expect(find.byType(PosterRailSkeleton), findsOneWidget);
    expect(_rail(), findsNothing);
    expect(find.text(_heading), findsNothing);
    expect(find.text('Everything has subtitles'), findsNothing);
    harness.server.waitingGate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(PosterRailSkeleton), findsNothing);
    expect(_rail(), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('a failed read offers a quiet retry and no rail', (tester) async {
    final harness = await _open(
      tester,
      arrange: (server) => server.waitingFailure = const Unreachable(),
    );

    expect(_rail(), findsNothing);
    expect(find.text('Everything has subtitles'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Movies without subtitles'), findsOneWidget);
    harness.server.waitingFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(harness.server.waitingReads, 2);
    expect(_rail(), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('one retry, not two, when the whole server is down', (
    tester,
  ) async {
    final harness = await _open(
      tester,
      arrange: (server) {
        server.waitingFailure = const Unreachable();
        server.summaryFailure = const Unreachable();
      },
    );

    expect(find.text('Retry'), findsOneWidget);
    harness.server.waitingFailure = null;
    harness.server.summaryFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(_rail(), findsOneWidget);
    expect(find.text('Movies without subtitles'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('keeps the last posters with their age when a read fails', (
    tester,
  ) async {
    final harness = await _open(tester);
    harness.server.waitingFailure = const Unreachable();
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();

    expect(_cards(), findsNWidgets(2));
    expect(find.textContaining('Saved data from'), findsWidgets);
    await harness.stop(tester);
  });

  testWidgets('keeps a green line with its age when a read of none fails', (
    tester,
  ) async {
    final harness = await _open(
      tester,
      arrange: (server) => server.waitingValue = [],
    );
    harness.server.waitingFailure = const Unreachable();
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();

    expect(find.text('Everything has subtitles'), findsNothing);
    expect(find.textContaining('Saved data from'), findsWidgets);
    await harness.stop(tester);
  });

  testWidgets('with more than twelve the position counts the twelve shown', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _open(
      tester,
      arrange: (server) => server.waitingValue = [
        for (var id = 1; id <= 15; id++) _show(id, 'Show $id'),
      ],
    );

    expect(
      find.bySemanticsLabel(RegExp(r'^Show 1, .*, 1 of 12$')),
      findsOneWidget,
    );
    await tester.drag(
      find.descendant(of: _rail(), matching: find.byType(ListView)),
      const Offset(-20000, 0),
    );
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp(r'^Show 12, .*, 12 of 12$')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp(r'of 15$')), findsNothing);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('a list read in part says so and offers a Retry', (tester) async {
    final harness = await _open(
      tester,
      arrange: (server) => server.waitingPartial = true,
    );

    expect(_cards(), findsNWidgets(2));
    expect(find.text('Some of this list could not be read'), findsOneWidget);
    expect(find.text('Everything has subtitles'), findsNothing);
    final retry = tester.getSize(find.widgetWithText(TextButton, 'Retry'));
    expect(retry.height, greaterThanOrEqualTo(48));
    harness.server.waitingPartial = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(harness.server.waitingReads, 2);
    expect(find.text('Some of this list could not be read'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('a partial read of nothing is not a green line', (tester) async {
    final harness = await _open(
      tester,
      arrange: (server) {
        server.waitingValue = [];
        server.waitingPartial = true;
      },
    );

    expect(find.text('Everything has subtitles'), findsNothing);
    expect(find.text('Some of this list could not be read'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('the line under a poster has room for two lines', (tester) async {
    final harness = await _open(tester);

    final reason = tester.widget<Text>(
      find.descendant(
        of: _card('Night Harbour'),
        matching: find.text('3 episodes, Swedish'),
      ),
    );
    expect(reason.maxLines, 2);
    await harness.stop(tester);
  });

  testWidgets('a complete read says nothing about a partial one', (
    tester,
  ) async {
    final harness = await _open(tester);

    expect(find.text('Some of this list could not be read'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('a partial read stays partial next to the age of old data', (
    tester,
  ) async {
    final harness = await _open(
      tester,
      arrange: (server) => server.waitingPartial = true,
    );
    harness.server.waitingFailure = const Unreachable();
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.text('Some of this list could not be read'), findsOneWidget);
    expect(find.textContaining('Saved data from'), findsWidgets);
    expect(_cards(), findsNWidgets(2));
    await harness.stop(tester);
  });

  for (final scale in [1.0, 2.0, 3.0]) {
    testWidgets(
      'the last poster fits at 320 dp and ${scale * 100}% text, and so does '
      'the partial line',
      (tester) async {
        final harness = await _open(
          tester,
          size: const Size(320, 900),
          textScale: scale,
          arrange: (server) {
            server.waitingPartial = true;
            server.waitingValue = [
              for (var id = 1; id <= 12; id++)
                _film(id, 'Film $id', languages: ['Thai']),
            ];
          },
        );

        final strip = find.descendant(
          of: _rail(),
          matching: find.byType(ListView),
        );
        await tester.ensureVisible(strip);
        await tester.pumpAndSettle();
        await tester.drag(strip, const Offset(-20000, 0));
        await tester.pumpAndSettle();
        final last = _card('Film 12');
        expect(last, findsOneWidget);
        final texts = find.descendant(of: last, matching: find.byType(Text));
        expectTextFits(texts);
        for (final element in texts.evaluate()) {
          expect(
            (element.renderObject! as RenderParagraph).didExceedMaxLines,
            isFalse,
            reason: '${(element.widget as Text).data} is cut off',
          );
        }
        final line = find.text('Some of this list could not be read');
        expectTextFits(line);
        for (final element in line.evaluate()) {
          expect(
            (element.renderObject! as RenderParagraph).didExceedMaxLines,
            isFalse,
          );
        }
        expect(tester.takeException(), isNull);
        await harness.stop(tester);
      },
    );
  }

  for (final width in [360.0, 600.0, 1000.0, 1200.0]) {
    testWidgets(
      'the partial line keeps the page margin at ${width.toInt()} dp',
      (tester) async {
        final harness = await _open(
          tester,
          size: Size(width, 2400),
          arrange: (server) => server.waitingPartial = true,
        );

        final line = find.text('Some of this list could not be read');
        final margin = pageMargin(tester.element(line));
        expect(tester.getTopLeft(line).dx, margin);
        expect(
          tester.getTopRight(find.widgetWithText(TextButton, 'Retry')).dx,
          width - margin,
        );
        await harness.stop(tester);
      },
    );
  }

  testWidgets('right to left, the partial line starts on the right margin', (
    tester,
  ) async {
    final harness = await _open(
      tester,
      size: const Size(400, 2400),
      rtl: true,
      arrange: (server) => server.waitingPartial = true,
    );

    final line = find.text('Some of this list could not be read');
    final margin = pageMargin(tester.element(line));
    expect(tester.getTopRight(line).dx, 400 - margin);
    expect(
      tester.getTopLeft(find.widgetWithText(TextButton, 'Retry')).dx,
      margin,
    );
    await harness.stop(tester);
  });

  for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
    for (final trueBlack in [false, true]) {
      testWidgets('the partial line and its Retry are accessible at 320 dp and '
          '${scale * 100}% text${trueBlack ? ', true black' : ''}', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final harness = await _open(
          tester,
          size: const Size(320, 640),
          textScale: scale,
          trueBlack: trueBlack,
          arrange: (server) => server.waitingPartial = true,
        );

        expect(
          MediaQuery.textScalerOf(tester.element(_rail())).scale(10),
          closeTo(10 * scale, 0.001),
        );
        final line = find.text('Some of this list could not be read');
        final retry = find.widgetWithText(TextButton, 'Retry');
        await tester.ensureVisible(line);
        for (final text in [line, retry]) {
          expectTextFits(text);
          final paragraphs = find.descendant(
            of: find.ancestor(of: text, matching: find.byType(Row)).first,
            matching: find.byType(RichText),
          );
          for (final element in paragraphs.evaluate()) {
            expect(
              (element.renderObject! as RenderParagraph).didExceedMaxLines,
              isFalse,
            );
          }
        }
        expect(
          tester.getSize(find.widgetWithText(TextButton, 'Retry')).height,
          greaterThanOrEqualTo(48),
        );
        await expectAccessibleThroughout(
          tester,
          pages: 200,
          bothThemes: !trueBlack,
        );
        semantics.dispose();
        await harness.stop(tester);
      });
    }
  }

  testWidgets('opening the page reads the list once and a refresh again', (
    tester,
  ) async {
    final harness = await _open(tester);
    expect(harness.server.waitingReads, 1);

    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();

    expect(harness.server.summaryReads, 2, reason: 'summary');
    expect(harness.server.waitingReads, 2);
    await harness.stop(tester);
  });

  testWidgets('a poster asks for its picture on the Bazarr server', (
    tester,
  ) async {
    final counter = _CountingHttp();
    final previous = HttpOverrides.current;
    HttpOverrides.global = counter;
    addTearDown(() => HttpOverrides.global = previous);
    final harness = await _open(tester);

    expect(harness.spy.askedPaths, [
      'images/series/MediaCover/1/poster-250.jpg',
      'images/movies/MediaCover/2/poster-500.jpg',
    ]);
    expect(harness.spy.asked, isEmpty);
    final pictures = find.descendant(
      of: _cards(),
      matching: find.byType(Image),
    );
    expect(pictures, findsNWidgets(2));
    for (final element in pictures.evaluate()) {
      var provider = (element.widget as Image).image;
      while (provider is ResizeImage) {
        provider = provider.imageProvider;
      }
      expect(provider, isA<MemoryImage>());
    }
    expect(counter.clients, 0);
    await harness.stop(tester);
  });

  testWidgets('a title without a poster shows a typographic tile', (
    tester,
  ) async {
    final counter = _CountingHttp();
    final previous = HttpOverrides.current;
    HttpOverrides.global = counter;
    addTearDown(() => HttpOverrides.global = previous);
    final harness = await _open(
      tester,
      arrange: (server) => server.waitingValue = [
        _show(1, 'Night Harbour', poster: false),
        _film(2, 'Paper Moon', poster: false),
      ],
    );

    expect(_cards(), findsNWidgets(2));
    expect(harness.spy.askedPaths, isEmpty);
    expect(
      find.descendant(of: _cards(), matching: find.byType(Image)),
      findsNothing,
    );
    expect(
      find.descendant(
        of: _cards(),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is FadeInImage ||
              (widget is DecoratedBox &&
                  widget.decoration is BoxDecoration &&
                  (widget.decoration as BoxDecoration).image != null),
        ),
      ),
      findsNothing,
    );
    expect(counter.clients, 0);
    await harness.stop(tester);
  });

  testWidgets('a poster is a button that reads title, state and languages', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _open(
      tester,
      arrange: (server) => server.waitingValue = [
        _show(1, 'Night Harbour', languages: ['Swedish', 'Danish']),
        _film(2, 'Paper Moon'),
      ],
    );

    final show = tester.getSemantics(
      find.bySemanticsLabel(RegExp(r'^Night Harbour')),
    );
    expect(
      show.label,
      'Night Harbour, Missing subtitles, 3 episodes, Swedish, Danish, 1 of 2',
    );
    expect(show.flagsCollection.isButton, isTrue);
    expect(show.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    final film = tester.getSemantics(
      find.bySemanticsLabel(RegExp(r'^Paper Moon')),
    );
    expect(film.label, 'Paper Moon, Missing subtitles, Swedish, 2 of 2');
    expect(
      find.bySemanticsLabel('Waiting for subtitles, 2 titles'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('See all Waiting for subtitles'), findsOne);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('the loading skeleton and the green line are named', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _open(
      tester,
      settleAll: false,
      arrange: (server) => server.waitingGate = Completer<void>(),
    );
    expect(find.bySemanticsLabel('Loading'), findsWidgets);
    harness.server.waitingGate!.complete();
    harness.server.waitingValue = [];
    await tester.pumpAndSettle();
    await harness.pump(tester);
    expect(find.bySemanticsLabel('Everything has subtitles'), findsOneWidget);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('every control of the rail is at least 48 dp', (tester) async {
    final harness = await _open(
      tester,
      arrange: (server) => server.waitingFailure = const Unreachable(),
    );
    final retry = tester.getSize(find.widgetWithText(TextButton, 'Retry'));
    expect(retry.width, greaterThanOrEqualTo(48));
    expect(retry.height, greaterThanOrEqualTo(48));
    harness.server.waitingFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    for (final card in _cards().evaluate()) {
      final size = tester.getSize(find.byWidget(card.widget));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }
    final seeAll = tester.getSize(find.widgetWithText(TextButton, 'See all'));
    expect(seeAll.width, greaterThanOrEqualTo(48));
    expect(seeAll.height, greaterThanOrEqualTo(48));
    final inkWell = tester.getSize(
      find.descendant(of: _cards().first, matching: find.byType(InkWell)).first,
    );
    expect(inkWell.width, greaterThanOrEqualTo(48));
    expect(inkWell.height, greaterThanOrEqualTo(48));
    await harness.stop(tester);
  });

  for (final width in [360.0, 600.0, 1000.0, 1200.0]) {
    testWidgets('the rail keeps the page margin at ${width.toInt()} dp', (
      tester,
    ) async {
      final harness = await _open(tester, size: Size(width, 2400));

      final margin = pageMargin(tester.element(_rail()));
      expect(tester.getTopLeft(find.text(_heading)).dx, margin);
      expect(tester.getTopLeft(find.byType(PosterCard).first).dx, margin);
      expect(tester.getTopLeft(find.text('See all')).dx, margin);
      await harness.stop(tester);
    });

    testWidgets('the green line keeps the page margin at ${width.toInt()} dp', (
      tester,
    ) async {
      final harness = await _open(
        tester,
        size: Size(width, 2400),
        arrange: (server) => server.waitingValue = [],
      );

      final margin = pageMargin(
        tester.element(find.text('Everything has subtitles')),
      );
      expect(
        tester
            .getTopLeft(
              find.ancestor(
                of: find.text('Everything has subtitles'),
                matching: find.byType(DecoratedBox),
              ),
            )
            .dx,
        margin,
      );
      await harness.stop(tester);
    });
  }

  testWidgets('right to left, the rail starts on the right margin', (
    tester,
  ) async {
    final harness = await _open(tester, size: const Size(400, 2400), rtl: true);

    final margin = pageMargin(tester.element(_rail()));
    expect(tester.getTopRight(find.byType(PosterCard).first).dx, 400 - margin);
    expect(tester.getTopRight(find.text(_heading)).dx, 400 - margin);
    expect(tester.getTopRight(find.text('See all')).dx, 400 - margin);
    await harness.stop(tester);
  });

  testWidgets('right to left, the green line starts on the right margin', (
    tester,
  ) async {
    final harness = await _open(
      tester,
      size: const Size(400, 2400),
      rtl: true,
      arrange: (server) => server.waitingValue = [],
    );

    final margin = pageMargin(
      tester.element(find.text('Everything has subtitles')),
    );
    expect(
      tester
          .getTopRight(
            find.ancestor(
              of: find.text('Everything has subtitles'),
              matching: find.byType(DecoratedBox),
            ),
          )
          .dx,
      400 - margin,
    );
    await harness.stop(tester);
  });

  for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
    for (final trueBlack in [false, true]) {
      testWidgets('the rail is accessible at 320 dp and ${scale * 100}% text'
          '${trueBlack ? ', true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = await _open(
          tester,
          size: const Size(320, 640),
          textScale: scale,
          trueBlack: trueBlack,
          arrange: (server) => server.waitingValue = [
            _show(1, 'Night Harbour', languages: ['Swedish', 'Danish']),
            _film(2, 'Paper Moon'),
          ],
        );

        expect(tester.takeException(), isNull);
        expect(
          MediaQuery.textScalerOf(tester.element(_rail())).scale(10),
          closeTo(10 * scale, 0.001),
        );
        for (final text in [find.text(_heading), find.text('See all')]) {
          expectTextFits(text);
          for (final element in text.evaluate()) {
            expect(
              (element.renderObject! as RenderParagraph).didExceedMaxLines,
              isFalse,
              reason:
                  '${(element.widget as Text).data} is cut off ${(element.renderObject! as RenderParagraph).size}',
            );
          }
        }
        await expectAccessibleThroughout(
          tester,
          pages: 200,
          bothThemes: !trueBlack,
        );
        semantics.dispose();
        await harness.stop(tester);
      });
    }
  }

  for (final scale in [1.0, 2.0, 3.0]) {
    testWidgets('the green line and the retry are accessible at 320 dp and '
        '${scale * 100}% text', (tester) async {
      final semantics = tester.ensureSemantics();
      final harness = await _open(
        tester,
        size: const Size(320, 640),
        textScale: scale,
        arrange: (server) => server.waitingValue = [],
      );

      expectTextFits(find.text('Everything has subtitles'));
      for (final element in find.text('Everything has subtitles').evaluate()) {
        expect(
          (element.renderObject! as RenderParagraph).didExceedMaxLines,
          isFalse,
        );
      }
      await expectAccessibleThroughout(tester, pages: 200);
      semantics.dispose();
      await harness.stop(tester);
    });

    testWidgets(
      'a failed rail is accessible at 320 dp and ${scale * 100}% text',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = await _open(
          tester,
          size: const Size(320, 640),
          textScale: scale,
          arrange: (server) => server.waitingFailure = const Unreachable(),
        );

        expect(find.text('Retry'), findsOneWidget);
        expectTextFits(find.text('Retry'));
        await expectAccessibleThroughout(tester, pages: 200);
        semantics.dispose();
        await harness.stop(tester);
      },
    );
  }
}

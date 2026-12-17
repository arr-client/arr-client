import 'dart:async';

import 'package:bazarr/bazarr_module.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _series = '/instances/$instanceId/bazarr/subtitles/series/1';

const _plain = {
  'name': 'English',
  'code2': 'en',
  'code3': 'eng',
  'forced': false,
  'hi': false,
};

const _forced = {
  'name': 'Italian',
  'code2': 'it',
  'code3': 'ita',
  'forced': true,
  'hi': false,
};

Map<String, Object?> _episode(
  int id, {
  Object? season = 1,
  List<Object?> missing = const [],
  Object? path = '/redacted/file.mkv',
}) {
  final record = records('episodes_series_1').first;
  record['sonarrEpisodeId'] = id;
  record['episode'] = id;
  record['title'] = 'Ep $id';
  if (season == null) {
    record.remove('season');
  } else {
    record['season'] = season;
  }
  record['missing_subtitles'] = missing;
  record['path'] = path;
  return record;
}

List<Map<String, Object?>> _show() => [
  _episode(1, season: 0),
  _episode(2, missing: [_plain]),
  _episode(3, missing: [_forced]),
  _episode(4, season: 2),
  _episode(5, season: 2),
  _episode(6, season: 4, path: null),
  _episode(7, season: null, missing: [_plain]),
];

class _Held extends FakeBazarr {
  _Held(this.gate);

  final Completer<void> gate;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final answer = await super.send(request);
    if (asked(request) == 'GET series') await gate.future;
    return answer;
  }
}

FakeBazarr _server(
  List<Map<String, Object?>> episodes, {
  bool noProfile = false,
  bool seriesFails = false,
  Completer<void>? gate,
}) {
  final server = gate == null ? FakeBazarr() : _Held(gate);
  if (seriesFails) {
    server.routes['GET series'] = failedAnswer(const Unreachable());
  }
  if (noProfile) {
    server.routes['GET series'] = jsonAnswer(fixture('series_no_profile'));
  }
  server.routes['GET episodes'] = jsonAnswer({'data': episodes});
  return server;
}

Future<Harness> _open(
  WidgetTester tester,
  List<Map<String, Object?>> episodes, {
  Size size = const Size(400, 3000),
  double textScale = 1,
  ThemeData? theme,
  bool noProfile = false,
  bool seriesFails = false,
  Completer<void>? gate,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = Harness(
    latest,
    _server(
      episodes,
      noProfile: noProfile,
      seriesFails: seriesFails,
      gate: gate,
    ),
  );
  final module = BazarrModule();
  final router = GoRouter(
    initialLocation: _series,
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
        theme: theme ?? ArrTheme.light(),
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

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _heading(String pattern) => find.bySemanticsLabel(RegExp(pattern));

double _top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text)).dy;

void main() {
  testWidgets('groups the episodes under a heading per season', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, _show());

    final names = ['Season 4', 'Season 2', 'Season 1', 'Specials', 'Other'];
    for (final name in names) {
      expect(find.text(name), findsOneWidget);
    }
    final tops = [for (final name in names) _top(tester, name)];
    expect([...tops]..sort(), tops);
    semantics.dispose();
  });

  testWidgets('counts each season from its own episodes, in words', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, _show());

    expect(find.text('1 of 1 episodes have every subtitle'), findsOneWidget);
    expect(find.text('0 of 2 episodes have every subtitle'), findsOneWidget);
    expect(find.text('2 of 2 episodes have every subtitle'), findsOneWidget);
    expect(find.text('0 of 1 episodes have every subtitle'), findsNWidgets(2));
    expect(find.text('No episode files'), findsOneWidget);
    expect(find.text('Complete'), findsNWidgets(2));
    expect(find.text('Missing 1'), findsWidgets);
    expect(find.byType(LinearProgressIndicator), findsNWidgets(5));
    semantics.dispose();
  });

  testWidgets('says each heading is a header and what a tap does', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, _show());

    final node = tester.getSemantics(
      _heading('^Complete, Season 2, 2 of 2 episodes have every subtitle, '),
    );
    expect(node.flagsCollection.isHeader, isTrue);
    expect(node.label, endsWith('collapsed'));
    final open = tester.getSemantics(_heading('^Missing 1, Season 1, '));
    expect(open.flagsCollection.isHeader, isTrue);
    expect(open.label, endsWith('expanded'));
    semantics.dispose();
  });

  testWidgets('collapses the complete seasons and keeps the choice', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, _show());

    expect(find.textContaining('Ep 1'), findsNothing);
    expect(find.textContaining('Ep 2'), findsOneWidget);
    expect(find.textContaining('Ep 4'), findsNothing);
    expect(find.textContaining('Ep 5'), findsNothing);
    expect(find.textContaining('Ep 6'), findsOneWidget);

    await _tap(tester, find.text('Season 2'));
    expect(find.textContaining('Ep 4'), findsOneWidget);
    expect(find.textContaining('Ep 5'), findsOneWidget);
    expect(_heading('^Complete, Season 2, .*expanded'), findsOneWidget);

    await _tap(tester, find.text('Season 1'));
    expect(find.textContaining('Ep 2'), findsNothing);
    expect(find.textContaining('Ep 4'), findsOneWidget);
    expect(_heading('^Missing 1, Season 1, .*collapsed'), findsOneWidget);

    await _tap(tester, find.text('Specials'));
    expect(find.textContaining('Ep 1'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('tints and words every episode by its own state', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, _show());
    await _tap(tester, find.text('Specials'));

    expect(
      _heading('^Complete: 0x1 - Ep 1[.] 2 subtitle files\$'),
      findsOneWidget,
    );
    expect(
      _heading('^Missing 1: 1x2 - Ep 2[.] Missing: en[.] 2 subtitle files\$'),
      findsOneWidget,
    );
    expect(
      _heading('^Only forced or hearing impaired missing: 1x3 - Ep 3[.] '),
      findsOneWidget,
    );
    expect(find.text('Only forced or hearing impaired missing'), findsWidgets);
    expect(find.byIcon(Icons.check_circle_outline), findsWidgets);
    expect(find.byIcon(Icons.error_outline), findsWidgets);
    expect(find.byIcon(Icons.subtitles_off_outlined), findsWidgets);
    expect(find.text('Missing: en'), findsNWidgets(2));
    semantics.dispose();
  });

  testWidgets('says No file in grey for an episode the server lists no path', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final show = _show();
    show[5]['missing_subtitles'] = [_plain];
    await _open(tester, show);

    expect(find.text('No file'), findsOneWidget);
    expect(find.byIcon(Icons.videocam_off_outlined), findsWidgets);
    expect(_heading('^No file: 4x6 - Ep 6[.]'), findsOneWidget);
    expect(find.text('Missing: en'), findsNWidgets(2));
    final card = find.ancestor(
      of: find.text('No file'),
      matching: find.byType(Material),
    );
    expect(
      tester.widget<Material>(card.first).color,
      ItemStateColors.light.unmonitored.container,
    );
    semantics.dispose();
  });

  testWidgets('Missing only hides what is complete and says how many', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, _show());
    expect(find.text('No episode hidden'), findsNothing);

    await _tap(tester, find.widgetWithText(FilterChip, 'Missing only'));

    expect(find.text('4 episodes hidden'), findsOneWidget);
    expect(find.text('Specials'), findsNothing);
    expect(find.text('Season 2'), findsNothing);
    expect(find.text('Season 4'), findsNothing);
    expect(find.text('Season 1'), findsOneWidget);
    expect(find.text('Other'), findsOneWidget);
    expect(find.textContaining('Ep 2'), findsOneWidget);
    expect(find.textContaining('Ep 3'), findsOneWidget);
    expect(find.textContaining('Ep 7'), findsOneWidget);

    await _tap(tester, find.widgetWithText(FilterChip, 'Missing only'));
    expect(find.text('Specials'), findsOneWidget);
    expect(find.text('4 episodes hidden'), findsNothing);
    semantics.dispose();
  });

  testWidgets('Missing only with nothing missing says so and offers all', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, [_episode(1), _episode(2, season: 2)]);

    await _tap(tester, find.widgetWithText(FilterChip, 'Missing only'));

    expect(find.text('Every episode has every subtitle'), findsOneWidget);
    expect(find.text('Season 1'), findsNothing);
    await _tap(tester, find.text('Show all episodes'));
    expect(find.text('Every episode has every subtitle'), findsNothing);
    expect(find.text('Season 1'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Missing only does not call episodes with no file complete', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, [_episode(1), _episode(2, path: null)]);

    await _tap(tester, find.widgetWithText(FilterChip, 'Missing only'));

    expect(find.text('Every episode has every subtitle'), findsNothing);
    expect(
      find.text('Nothing is missing. 1 episode is not searched.'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('never calls an episode of a series with no profile complete', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, [
      _episode(1),
      _episode(2),
      _episode(3, season: 2),
    ], noProfile: true);

    expect(find.text('Complete'), findsNothing);
    expect(find.textContaining('have every subtitle'), findsNWidgets(2));
    expect(find.text('No language profile'), findsWidgets);
    expect(find.byIcon(Icons.block), findsWidgets);
    expect(find.textContaining('Ep 1'), findsOneWidget);
    expect(find.textContaining('Ep 3'), findsOneWidget);
    expect(_heading('^No language profile: 1x1 - Ep 1[.]'), findsOneWidget);
    expect(
      _heading('^No language profile, Season 1, .*expanded'),
      findsOneWidget,
    );

    await _tap(tester, find.widgetWithText(FilterChip, 'Missing only'));
    expect(
      find.text(
        'Nothing to judge: Bazarr never searches a series with no language '
        'profile.',
      ),
      findsOneWidget,
    );
    expect(find.text('Every episode has every subtitle'), findsNothing);
    semantics.dispose();
  });

  testWidgets('does not call episodes complete while the profile is loading', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final gate = Completer<void>();
    await _open(
      tester,
      [_episode(1), _episode(2, season: 2)],
      noProfile: true,
      gate: gate,
    );

    expect(find.text('Complete'), findsNothing);
    expect(find.text('Language profile not read'), findsWidgets);
    expect(find.textContaining('Ep 1'), findsOneWidget);
    expect(find.textContaining('have every subtitle'), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Language profile not read'), findsNothing);
    expect(find.text('No language profile'), findsWidgets);
    expect(find.text('Complete'), findsNothing);
    semantics.dispose();
  });

  testWidgets('does not call episodes complete when the profile read fails', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, [
      _episode(1),
      _episode(2, season: 2),
    ], seriesFails: true);

    expect(find.text('Complete'), findsNothing);
    expect(find.text('Language profile not read'), findsWidgets);
    expect(
      find.text(
        'Complete cannot be told until the language profile is read. '
        'Refresh to try again.',
      ),
      findsWidgets,
    );
    expect(find.textContaining('Ep 1'), findsOneWidget);
    expect(find.textContaining('Ep 2'), findsOneWidget);

    await _tap(tester, find.widgetWithText(FilterChip, 'Missing only'));
    expect(find.text('Every episode has every subtitle'), findsNothing);
    expect(find.textContaining('has not been read'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('says how many episodes of a season are not monitored', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final show = [_episode(1), _episode(2), _episode(3)];
    show[2]['monitored'] = false;
    await _open(tester, show);

    expect(find.text('1 episode not monitored'), findsOneWidget);
    expect(find.text('2 of 3 episodes have every subtitle'), findsOneWidget);
    expect(
      _heading('^Complete, Season 1, .*, 1 episode not monitored, '),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('says Not monitored for an unmonitored season, not Missing', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final show = [
      _episode(1, missing: [_plain]),
      _episode(2, missing: [_plain]),
      _episode(3, season: 2, missing: [_plain]),
    ];
    show[0]['monitored'] = false;
    show[1]['monitored'] = false;
    await _open(tester, show);

    expect(find.text('Not monitored'), findsNWidgets(3));
    expect(find.text('Missing 1'), findsWidgets);
    expect(_heading('^Not monitored, Season 1, '), findsOneWidget);
    expect(_heading('^Missing 1, Season 2, '), findsOneWidget);
    expect(_heading('^Not monitored: 1x1 - Ep 1[.]'), findsOneWidget);
    expect(find.byIcon(Icons.visibility_off_outlined), findsWidgets);

    await _tap(tester, find.widgetWithText(FilterChip, 'Missing only'));
    expect(find.text('Season 1'), findsNothing);
    expect(find.text('Season 2'), findsOneWidget);
    expect(find.text('2 episodes hidden'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('opens the episode that was tapped after grouping and filter', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _open(tester, _show());

    await _tap(tester, find.widgetWithText(FilterChip, 'Missing only'));
    harness.server.requests.clear();
    await _tap(tester, find.textContaining('Ep 3'));

    expect(find.text('Subtitle files'), findsOneWidget);
    final reads = [
      for (final request in harness.server.requests)
        if (asked(request) == 'GET episodes') queryOf(request),
    ];
    expect(reads.last['episodeid[]'], '3');
    expect(
      harness.server.requests.where((r) => r.method != HttpMethod.get),
      isEmpty,
    );
    semantics.dispose();
  });

  testWidgets('opens the right episode of a season that was expanded', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _open(tester, _show());

    await _tap(tester, find.text('Season 2'));
    harness.server.requests.clear();
    await _tap(tester, find.textContaining('Ep 5'));

    final reads = [
      for (final request in harness.server.requests)
        if (asked(request) == 'GET episodes') queryOf(request),
    ];
    expect(reads.last['episodeid[]'], '5');
    semantics.dispose();
  });

  testWidgets('builds only the rows in view for a series of 400 episodes', (
    tester,
  ) async {
    final long = [
      for (var id = 1; id <= 400; id++) _episode(id, missing: [_plain]),
    ];
    await _open(tester, long, size: const Size(400, 800));

    expect(find.text('Season 1'), findsOneWidget);
    expect(find.textContaining('Ep '), findsWidgets);
    expect(find.textContaining('Ep ').evaluate().length, lessThan(40));
    expect(find.textContaining('Ep 400'), findsNothing);
    for (var step = 0; step < 200; step++) {
      if (find.textContaining('Ep 400').evaluate().isNotEmpty) break;
      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pump();
    }
    expect(find.textContaining('Ep 400'), findsOneWidget);
  });

  testWidgets('leaves no space for a poster when artwork is off', (
    tester,
  ) async {
    await _open(tester, _show());

    expect(find.byType(Image), findsNothing);
    expect(find.text('Specials'), findsOneWidget);
  });

  testWidgets('keeps the empty series as before', (tester) async {
    await _open(tester, []);

    expect(
      find.text('Bazarr lists no episodes for this series.'),
      findsOneWidget,
    );
    expect(find.byType(FilterChip), findsNothing);
  });

  for (final (name, theme) in [
    ('light', ArrTheme.light()),
    ('dark', ArrTheme.dark()),
    ('true black', ArrTheme.dark(trueBlack: true)),
  ]) {
    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('fits 320 dp at $scale x text in the $name theme', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final show = _show();
        show[1]['title'] =
            'A very long episode title that goes on and on and on';
        await _open(
          tester,
          show,
          size: const Size(320, 640),
          textScale: scale,
          theme: theme,
        );
        final surface = Theme.of(tester.element(find.byType(Scaffold).first))
            .colorScheme
            .surface;
        switch (name) {
          case 'light':
            expect(surface.computeLuminance(), greaterThan(0.5));
          case 'dark':
            expect(surface.computeLuminance(), lessThan(0.05));
          default:
            expect(surface.computeLuminance(), 0);
        }

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        expect(tester.takeException(), isNull);
        semantics.dispose();
      });
    }
  }

  for (final scenario in [
    'profile failed',
    'profile loading',
    'not monitored',
  ]) {
    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final scale in [1.0, 2.0, 3.0]) {
        testWidgets(
          'fits 320 dp at $scale x text in the $name theme: $scenario',
          (tester) async {
            final semantics = tester.ensureSemantics();
            final show = [
              _episode(1),
              _episode(2),
              _episode(3),
              _episode(4, season: 2),
            ];
            show[0]['title'] = 'A very long episode title that goes on and on';
            if (scenario == 'not monitored') {
              show[2]['monitored'] = false;
              show[3]['monitored'] = false;
              show[3]['path'] = null;
            }
            final gate = Completer<void>();
            addTearDown(() {
              if (!gate.isCompleted) gate.complete();
            });
            await _open(
              tester,
              show,
              size: const Size(320, 640),
              textScale: scale,
              theme: theme,
              seriesFails: scenario == 'profile failed',
              gate: scenario == 'profile loading' ? gate : null,
            );
            if (scenario != 'not monitored') {
              expect(find.text('Language profile not read'), findsWidgets);
            } else if (scale == 1) {
              expect(find.text('1 episode not monitored'), findsOneWidget);
            }
            final surface = Theme.of(
              tester.element(find.byType(Scaffold).first),
            ).colorScheme.surface;
            switch (name) {
              case 'light':
                expect(surface.computeLuminance(), greaterThan(0.5));
              case 'dark':
                expect(surface.computeLuminance(), lessThan(0.05));
              default:
                expect(surface.computeLuminance(), 0);
            }

            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
            await expectLater(tester, meetsGuideline(textContrastGuideline));
            expect(tester.takeException(), isNull);
            semantics.dispose();
          },
        );
      }
    }
  }

  testWidgets('wraps the unread-profile note and the not-monitored line', (
    tester,
  ) async {
    final show = [_episode(1), _episode(2), _episode(3)];
    show[2]['monitored'] = false;
    await _open(
      tester,
      show,
      size: const Size(320, 3000),
      textScale: 3,
      seriesFails: true,
    );
    expectTextFits(find.byType(Text));
    expect(tester.takeException(), isNull);
    expect(find.text('1 episode not monitored'), findsOneWidget);
  });

  testWidgets('refresh reads the profile again after a failed read', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _open(tester, [
      _episode(1),
      _episode(2, season: 2),
    ], seriesFails: true);
    int reads() => harness.server.sent.where((r) => r == 'GET series').length;
    expect(find.text('Language profile not read'), findsWidgets);
    expect(find.text('Complete'), findsNothing);
    final before = reads();

    harness.server.routes['GET series'] = jsonAnswer(fixture('series'));
    await _tap(tester, find.byTooltip('Refresh'));

    expect(reads(), before + 1);
    expect(find.text('Language profile not read'), findsNothing);
    expect(find.text('Complete'), findsWidgets);
    semantics.dispose();
  });

  testWidgets('refresh reads the profile again while it is loading', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final gate = Completer<void>();
    final harness = await _open(tester, [
      _episode(1),
      _episode(2, season: 2),
    ], gate: gate);
    int reads() => harness.server.sent.where((r) => r == 'GET series').length;
    expect(find.text('Language profile not read'), findsWidgets);
    final before = reads();

    await tester.tap(find.byTooltip('Refresh'));
    await tester.pump();
    expect(reads(), before + 1);
    expect(find.text('Language profile not read'), findsWidgets);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Language profile not read'), findsNothing);
    expect(find.text('Complete'), findsWidgets);
    semantics.dispose();
  });

  testWidgets('wraps headings, badges and the chip at 320 dp and 300%', (
    tester,
  ) async {
    await _open(tester, _show(), size: const Size(320, 3000), textScale: 3);

    expectChipLabelsFit(['Missing only']);
    expectTextFits(find.byType(Text));
    expect(tester.takeException(), isNull);
  });
}

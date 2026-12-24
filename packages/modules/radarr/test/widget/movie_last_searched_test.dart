import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radarr/radarr_module.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/library_support.dart';

class _NoArtwork implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
}

const _seven = '7.0.3.10918';

const _fiveSix = '5.6.0.8846';

String _threeDaysAgo() => DateTime.now()
    .toUtc()
    .subtract(const Duration(days: 3, hours: 1))
    .toIso8601String();

Map<String, Object?> _movie(
  String version, {
  bool missing = true,
  bool below = false,
  bool monitored = true,
  String? searched,
}) {
  final record = {
    ...(namingFixture(version, 'movie_1')! as Map<String, Object?>),
  }..remove('lastSearchTime');
  final file = record['movieFile']! as Map<String, Object?>;
  return {
    ...record,
    'monitored': monitored,
    'hasFile': !missing,
    if (missing)
      'movieFile': null
    else
      'movieFile': {...file, 'qualityCutoffNotMet': below},
    'lastSearchTime': ?searched,
  };
}

Harness _harness(String version, Map<String, Object?> movie) => Harness(
  FakeRadarr()
    ..answers['api/v3/movie/1'] = jsonAnswer(movie)
    ..answers['api/v3/credit'] = jsonAnswer(<Object>[])
    ..answers['api/v3/extrafile'] = jsonAnswer(<Object>[]),
  version,
);

Future<void> _show(
  WidgetTester tester,
  Harness harness, {
  double width = 412,
  double scale = 1,
  bool trueBlack = false,
}) async {
  useScreenSize(tester, width, 1100);
  final context = harness.context;
  final instance = InstanceContext(
    instance: context.instance,
    http: context.http,
    artwork: _NoArtwork(),
    navigator: context.navigator,
    cache: context.cache,
    logger: context.logger,
  );
  final screen = RadarrModule().routes().first;
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      child: MaterialApp(
        theme: ArrTheme.light(),
        darkTheme: ArrTheme.dark(trueBlack: trueBlack),
        localizationsDelegates: const [
          RadarrLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) =>
              screen.builder(context, instance, {'movieId': '1'}),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder get _line => find.byType(LastSearchedLine);

void main() {
  testWidgets('a missing movie says when Radarr last searched, with an icon', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _show(
      tester,
      _harness(_seven, _movie(_seven, searched: _threeDaysAgo())),
    );

    expect(find.text('Missing'), findsWidgets);
    expect(find.text('Last searched 3 days ago'), findsOneWidget);
    expect(find.byIcon(Icons.search), findsWidgets);
    expect(find.bySemanticsLabel('Last searched 3 days ago'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a missing movie Radarr 7 never searched for says so, in grey', (
    tester,
  ) async {
    await _show(tester, _harness(_seven, _movie(_seven)));

    expect(find.text('Never searched'), findsOneWidget);
    expect(find.byIcon(Icons.search_off), findsOneWidget);
    final text = tester.widget<Text>(find.text('Never searched'));
    final colors = Theme.of(tester.element(_line)).colorScheme;
    expect(text.style?.color, colors.onSurfaceVariant);
  });

  testWidgets('a version that does not send the field says nothing', (
    tester,
  ) async {
    await _show(tester, _harness(_fiveSix, _movie(_fiveSix)));

    expect(find.text('Missing'), findsWidgets);
    expect(find.text('Never searched'), findsNothing);
    expect(find.textContaining('searched'), findsNothing);
    expect(find.byIcon(Icons.search_off), findsNothing);
  });

  testWidgets('a time that arrives is shown on any version', (tester) async {
    await _show(
      tester,
      _harness(_fiveSix, _movie(_fiveSix, searched: _threeDaysAgo())),
    );

    expect(find.text('Last searched 3 days ago'), findsOneWidget);
  });

  testWidgets('a movie below its cutoff shows the line', (tester) async {
    await _show(
      tester,
      _harness(
        _seven,
        _movie(_seven, missing: false, below: true, searched: _threeDaysAgo()),
      ),
    );

    expect(find.text('Below cutoff'), findsOneWidget);
    expect(find.text('Last searched 3 days ago'), findsOneWidget);
  });

  for (final (name, movie) in [
    (
      'a downloaded movie that meets the cutoff',
      _movie(_seven, missing: false),
    ),
    ('a movie that is not monitored', _movie(_seven, monitored: false)),
    (
      'a movie below the cutoff that is not monitored',
      _movie(_seven, missing: false, below: true, monitored: false),
    ),
  ]) {
    testWidgets('$name shows no line', (tester) async {
      await _show(tester, _harness(_seven, movie));

      expect(_line, findsNothing);
      expect(find.text('Never searched'), findsNothing);
    });
  }

  testWidgets('a failed read says as last read with its age', (tester) async {
    final harness = _harness(_seven, _movie(_seven, searched: _threeDaysAgo()));
    await succeed(harness.library.item(movieRef(1)));
    harness.server.down = failedAnswer(const Unreachable());

    await _show(tester, harness);

    expect(
      find.text(
        'Last searched 3 days ago, as last read less than a minute ago',
      ),
      findsOneWidget,
    );

    harness.server.down = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Last searched 3 days ago'), findsOneWidget);
  });

  for (final scale in [for (var step = 4; step <= 12; step++) step / 4]) {
    for (final (trueBlack, name) in [
      (false, 'light and dark'),
      (true, 'light and true black'),
    ]) {
      testWidgets('the line fits at 320 dp, $scale x text, $name', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await _show(
          tester,
          _harness(_seven, _movie(_seven, searched: _threeDaysAgo())),
          width: narrowWidth,
          scale: scale,
          trueBlack: trueBlack,
        );

        await tester.scrollUntilVisible(
          _line,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(_line, findsOneWidget);
        await expectAccessibleThroughout(tester, pages: 60);
        semantics.dispose();
      });
    }
  }
}

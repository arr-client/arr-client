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

Map<String, Object?> _movie({
  bool below = true,
  bool monitored = true,
  bool hasFile = true,
}) {
  final record = fixture('movie_1')! as Map<String, Object?>;
  final file = record['movieFile']! as Map<String, Object?>;
  return {
    ...record,
    'monitored': monitored,
    'hasFile': hasFile,
    'movieFile': {...file, 'qualityCutoffNotMet': below},
  };
}

Harness _harness(Map<String, Object?> movie) => Harness(
  FakeRadarr()
    ..answers['api/v3/movie/1'] = jsonAnswer(movie)
    ..answers['api/v3/credit'] = jsonAnswer(<Object>[])
    ..answers['api/v3/extrafile'] = jsonAnswer(<Object>[]),
);

Future<void> _show(
  WidgetTester tester,
  Harness harness, {
  double width = 412,
  double scale = 1,
  bool trueBlack = false,
}) async {
  useScreenSize(tester, width, 800);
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

Finder get _chip => find.descendant(
  of: find.byType(StateChip),
  matching: find.text('Below cutoff'),
);

void main() {
  testWidgets('a downloaded movie below the cutoff keeps its green state and '
      'gains an orange chip with an icon and words', (tester) async {
    final semantics = tester.ensureSemantics();
    await _show(tester, _harness(_movie()));

    expect(find.textContaining('Available'), findsWidgets);
    expect(find.text('Downloaded'), findsNothing);
    expect(_chip, findsOneWidget);
    final chip = tester.widget<StateChip>(
      find.ancestor(of: _chip, matching: find.byType(StateChip)),
    );
    expect(chip.tone, ItemStateColors.light.needsAttention);
    expect(chip.icon, Icons.arrow_circle_up);
    expect(chip.tone, isNot(ItemStateColors.light.downloaded));
    expect(find.bySemanticsLabel('Below cutoff'), findsOneWidget);
    semantics.dispose();
  });

  for (final (name, movie) in [
    ('a file that meets the cutoff', _movie(below: false)),
    ('a movie that is not monitored', _movie(monitored: false)),
    ('a movie without a file', _movie(hasFile: false)),
  ]) {
    testWidgets('$name shows no chip', (tester) async {
      await _show(tester, _harness(movie));

      expect(find.text('Below cutoff'), findsNothing);
    });
  }

  for (final scale in [for (var step = 4; step <= 12; step++) step / 4]) {
    for (final (trueBlack, name) in [
      (false, 'light and dark'),
      (true, 'light and true black'),
    ]) {
      testWidgets('the chip fits at 320 dp, $scale x text, $name', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await _show(
          tester,
          _harness(_movie()),
          width: narrowWidth,
          scale: scale,
          trueBlack: trueBlack,
        );

        expect(_chip, findsOneWidget);
        await expectAccessibleThroughout(tester, pages: 80);
        semantics.dispose();
      });
    }
  }
}

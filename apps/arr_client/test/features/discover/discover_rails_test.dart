library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../home/support.dart' show ArtworkSpy;
import 'support.dart';

DiscoveryTitle _withPoster(int id, String name) => title(
  id,
  name: name,
  poster: MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$id.jpg'),
  ),
);

void main() {
  testWidgets('a shelf is a poster rail with a Request and an Add button', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(201, name: 'Fresh One'),
      title(202, name: 'Fresh Two'),
    ]);
    await home.pump(tester);

    expect(find.byType(PosterRail), findsWidgets);
    expect(find.byType(PosterCard), findsNWidgets(2));
    expect(find.widgetWithText(OutlinedButton, 'Request'), findsNWidgets(2));
    expect(find.widgetWithText(FilledButton, 'Add'), findsNWidgets(2));
    expect(
      tester.getSize(find.widgetWithText(FilledButton, 'Add').first).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      find.bySemanticsLabel(RegExp('^Fresh One, 2024, 1 of 2')),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('movies use the same rails', (tester) async {
    final home = await DiscoverHarness.start(tester, movies: true);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(201, name: 'Fresh Film', type: DiscoveryMediaType.movie),
    ]);
    await home.pump(tester);

    expect(find.byType(PosterCard), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Add'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a shelf that is loading keeps its heading and a placeholder', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester);
    final gate = home.seerr!.gate = Completer<void>();
    await home.pump(tester);

    expect(find.text('Missed it?'), findsOneWidget);
    expect(find.byType(PosterCard), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^Loading')), findsWidgets);
    gate.complete();
    await home.stop(tester);
  });

  testWidgets('a failed shelf keeps its heading, says so and retries', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester);
    home.seerr!.pages[DiscoveryCategory.trending] = const Err(Unreachable());
    home.seerr!.pages[DiscoveryCategory.popularSeries] = const Err(
      Unreachable(),
    );
    await home.pump(tester);

    expect(find.text('Missed it?'), findsOneWidget);
    expect(find.textContaining('Could not read'), findsWidgets);
    expect(find.byType(PosterCard), findsNothing);
    expect(find.text('Retry'), findsWidgets);
    await home.stop(tester);
  });

  testWidgets('with artwork off no image is asked for and none is built', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final home = await DiscoverHarness.start(tester);
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      _withPoster(201, 'Fresh One'),
    ]);
    await home.pump(tester, overrides: [spy.override]);

    expect(find.byType(PosterCard), findsOneWidget);
    expect(spy.served, isEmpty);
    expect(find.byType(Image, skipOffstage: false), findsNothing);
    await home.stop(tester);
  });

  testWidgets('with artwork on the loader is asked for the poster', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final home = await DiscoverHarness.start(tester);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      _withPoster(201, 'Fresh One'),
    ]);
    await home.pump(tester, overrides: [spy.override]);

    expect(spy.served, contains(Uri.parse('https://images.invalid/201.jpg')));
    await tester.pump(const Duration(seconds: 11));
    await home.stop(tester);
  });

  testWidgets('a long shelf builds only the cards near the screen', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(
      tester,
      size: const Size(320, 640),
    );
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      for (var n = 0; n < 40; n++) title(500 + n, name: 'Long Show $n'),
    ]);
    await home.pump(tester);

    final built = find.byType(PosterCard, skipOffstage: false);
    expect(built, findsWidgets);
    expect(built.evaluate().length, lessThan(15));
    expect(find.text('Long Show 39', skipOffstage: false), findsNothing);
    expect(
      find.bySemanticsLabel('Add Long Show 39 to your library'),
      findsNothing,
    );
    expect(
      find
          .widgetWithText(FilledButton, 'Add', skipOffstage: false)
          .evaluate()
          .length,
      lessThan(15),
    );
    await home.stop(tester);
  });

  for (final scale in [1.0, 1.5, 2.0, 3.0]) {
    for (final mode in ['light and dark', 'true black']) {
      testWidgets('320 dp at ${scale * 100}% text in $mode is accessible', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final home = await DiscoverHarness.start(
          tester,
          size: const Size(320, 640),
        );
        home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
          title(201, name: 'A Rather Long Show Name Indeed', year: null),
          title(202, name: 'Another One'),
        ]);
        await home.pump(
          tester,
          textScale: scale,
          trueBlack: mode == 'true black',
        );

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(
          tester,
          scrollable: find
              .descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable),
              )
              .first,
          bothThemes: mode != 'true black',
        );
        semantics.dispose();
        await home.stop(tester);
      });
    }
  }
}

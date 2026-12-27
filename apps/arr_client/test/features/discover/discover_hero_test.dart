library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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

Future<DiscoverHarness> _open(
  WidgetTester tester,
  ArtworkSpy spy, {
  bool artwork = true,
}) async {
  final home = await DiscoverHarness.start(tester);
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
    _withPoster(201, 'Fresh One'),
    _withPoster(202, 'Fresh Two'),
  ]);
  home.seerr!.pages[DiscoveryCategory.upcomingSeries] = pageOf([
    _withPoster(201, 'Fresh One'),
  ]);
  await home.pump(tester, overrides: [spy.override]);
  return home;
}

Future<void> _close(WidgetTester tester, DiscoverHarness home) async {
  await tester.pump(const Duration(seconds: 11));
  await tester.pump(const Duration(seconds: 11));
  await home.stop(tester);
}

Finder _firstCard() => find.byType(PosterCard).first;

void main() {
  testWidgets('no Discover poster is a Hero until one is tapped', (
    tester,
  ) async {
    final home = await _open(tester, ArtworkSpy());

    expect(find.byType(PosterCard), findsWidgets);
    expect(find.byType(Hero), findsNothing);
    await _close(tester, home);
  });

  testWidgets('a tapped Discover poster is the one Hero, and the same title in '
      'another rail does not clash', (tester) async {
    final spy = ArtworkSpy();
    final home = await _open(tester, spy);
    expect(spy.served, contains(Uri.parse('https://images.invalid/201.jpg')));
    final twice = find.byWidgetPredicate(
      (widget) => widget is PosterCard && widget.title == 'Fresh One',
    );
    expect(twice, findsNWidgets(2));

    await tester.tap(_firstCard());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(Hero), findsOneWidget);
    expect(tester.widget<Hero>(find.byType(Hero)).tag, (
      'title-poster',
      DiscoveryMediaType.series,
      201,
    ));
    expect(tester.takeException(), isNull);
    await _close(tester, home);
  });

  testWidgets('with Remove animations on no Discover poster is a Hero', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final home = await _open(tester, ArtworkSpy());

    await tester.tap(_firstCard());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(Hero), findsNothing);
    expect(tester.takeException(), isNull);
    await _close(tester, home);
  });

  testWidgets('with artwork off a Discover poster is typographic and never a '
      'Hero', (tester) async {
    final spy = ArtworkSpy();
    final home = await _open(tester, spy, artwork: false);

    await tester.tap(_firstCard());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(spy.served, isEmpty);
    expect(find.byType(Hero), findsNothing);
    expect(find.byType(Image, skipOffstage: false), findsNothing);
    expect(tester.takeException(), isNull);
    await _close(tester, home);
  });
}

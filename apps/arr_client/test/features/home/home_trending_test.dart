library;

import 'dart:async';

import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/discover/discover_rails_data.dart';
import 'package:arr_client/features/home/home_trending.dart';
import 'package:arr_client/features/home/services_strip.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart';
import '../../text_fits.dart';
import '../discover/support.dart' show FakeSeerr, pageOf, title;
import 'services_strip_test.dart' show location, noon;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.wanted,
  CapabilityKind.library,
  CapabilityKind.lookup,
  CapabilityKind.history,
};

class _SeerrModule extends FakeModule {
  _SeerrModule(this.seerr, [String id = 'seerr'])
    : super(
        id,
        offers: {CapabilityKind.discovery},
        category: ModuleCategory.requests,
      );

  final FakeSeerr seerr;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (DiscoveryProvider) => seerr..instanceId = context.instance.id,
      _ => null,
    };
    return found as T?;
  }
}

MediaImage _poster(String name) => MediaImage(
  type: MediaImageType.poster,
  remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
);

List<DiscoveryTitle> _fresh() => [
  title(1, name: 'Fresh Show', poster: _poster('one')),
  title(2, name: 'Fresh Film', type: DiscoveryMediaType.movie),
  title(3, name: 'Owned Show', availability: Availability.available),
  title(4, name: 'Partly Show', availability: Availability.partial),
  title(5, name: 'Waiting Show', availability: Availability.pending),
  title(6, name: 'Busy Show', availability: Availability.processing),
];

void _seedLibrary(HomeHarness home) {
  home
    ..airing('Films', 'Night Show', DateTime(2026, 11, 26, 20, 30))
    ..premiere('Films', 'Next Film', DateTime(2026, 11, 28), id: 2)
    ..imported('Films', 'Fresh Import', DateTime(2026, 11, 26, 9), id: 3);
}

void _seedMusic(HomeHarness home) {
  final id = home.ids['Films']!;
  home.server('Films')
    ..imports.add(
      ImportedItem(
        title: 'New Album',
        importedAt: DateTime(2026, 11, 26, 9).toUtc(),
        itemRef: ItemRef(instanceId: id, kind: MediaKind.album, remoteId: 40),
        quality: const Quality(id: 7, name: 'FLAC'),
      ),
    )
    ..releases.add(
      CalendarEvent(
        itemRef: ItemRef(instanceId: id, kind: MediaKind.album, remoteId: 41),
        title: 'Coming Album',
        date: DateTime(2026, 11, 30),
        dateKind: CalendarDateKind.digitalRelease,
        state: ItemState.missing,
      ),
    );
}

Future<(HomeHarness, FakeSeerr)> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3600),
  double? textScale,
  bool trueBlack = false,
  bool artwork = true,
  bool source = true,
  Completer<void>? gate,
  List<DiscoveryTitle>? titles,
  Page? answer,
  bool library = true,
  bool music = false,
  FakeSeerr? other,
}) async {
  final seerr = FakeSeerr()..gate = gate;
  if (answer != null) {
    seerr.pages[DiscoveryCategory.trending] = answer;
  } else {
    seerr.pages[DiscoveryCategory.trending] = pageOf(titles ?? _fresh());
  }
  final module = _SeerrModule(seerr);
  final second = other == null ? null : _SeerrModule(other, 'other');
  final home = await HomeHarness.start(
    tester,
    now: noon,
    size: size,
    offers: _offers,
    extra: [if (source) module, ?second],
  );
  if (library) _seedLibrary(home);
  if (music) _seedMusic(home);
  if (source) await home.app.add(module, 'Requests');
  if (second != null) await home.app.add(second, 'Other');
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(tester, textScale: textScale, trueBlack: trueBlack);
  if (gate == null) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 100));
  return (home, seerr);
}

typedef Page = Result<ResultPage<DiscoveryTitle>, ServiceFailure>;

Future<void> _finish(WidgetTester tester, HomeHarness home) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await home.app.stop(tester);
}

Finder _card(String name) => find
    .ancestor(
      of: find.text(name, skipOffstage: false),
      matching: find.byType(PosterCard, skipOffstage: false),
    )
    .first;

Finder _scrollable() => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

double _top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text).first).dy;

Finder _railOf(String heading) =>
    find.ancestor(of: find.text(heading), matching: find.byType(PosterRail));

int _realImages(WidgetTester tester) {
  var found = 0;
  for (final image in tester.widgetList<Image>(
    find.byType(Image, skipOffstage: false),
  )) {
    var provider = image.image;
    while (provider is ResizeImage) {
      provider = provider.imageProvider;
    }
    if (provider is! AssetImage && provider is! MemoryImage) found++;
  }
  return found;
}

Future<void> _pull(WidgetTester tester) async {
  unawaited(
    tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('logic', () {
    test('keeps only titles that are not held or requested', () {
      final kept = trendingNotHeld(_fresh());

      expect([for (final t in kept) t.title], ['Fresh Show', 'Fresh Film']);
    });

    test('a title with a request in progress is not kept', () {
      final requested = DiscoveryTitle(
        tmdbId: 9,
        mediaType: DiscoveryMediaType.movie,
        title: 'Asked For',
        availability: Availability.unknown,
        availability4k: Availability.unknown,
        requestStatus: RequestStatus.approved,
      );

      expect(trendingNotHeld([requested]), isEmpty);
    });

    test('a title that is only available in 4K is kept like Discover does', () {
      final fourK = DiscoveryTitle(
        tmdbId: 8,
        mediaType: DiscoveryMediaType.movie,
        title: 'Four K Only',
        availability: Availability.unknown,
        availability4k: Availability.available,
      );

      expect(standingOf(fourK), isNull);
      expect(trendingNotHeld([fourK]), [fourK]);
    });

    test('has no key without a discovery source', () {
      expect(trendingKeyOf(null), isNull);
    });
  });

  testWidgets('ends the title rails with Trending now, words and no pick', (
    tester,
  ) async {
    final (home, _) = await _open(tester);

    expect(find.text('Trending now'), findsOneWidget);
    expect(
      find.text('Trending on Requests. Not picked for you.'),
      findsOneWidget,
    );
    expect(_card('Fresh Show'), findsOneWidget);
    expect(_card('Fresh Film'), findsOneWidget);
    expect(find.textContaining('Recommended'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('has no rail and no heading without a discovery source', (
    tester,
  ) async {
    final (home, seerr) = await _open(tester, source: false);

    expect(find.text('Trending now'), findsNothing);
    expect(find.textContaining('Trending'), findsNothing);
    expect(find.byIcon(Icons.error_outline), findsNothing);
    expect(seerr.asked, isEmpty);
    expect(find.text('Your services'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('shows the shared poster skeleton while it loads', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final gate = Completer<void>();
    final (home, _) = await _open(tester, gate: gate);

    expect(find.text('Fresh Show', skipOffstage: false), findsNothing);
    expect(find.bySemanticsLabel('Loading Trending now'), findsOneWidget);
    expect(find.text('Trending now'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Loading Trending now'), findsNothing);
    expect(_card('Fresh Show'), findsOneWidget);
    semantics.dispose();
    await _finish(tester, home);
  });

  testWidgets('a failed read disappears quietly and leaves the rest', (
    tester,
  ) async {
    final (home, seerr) = await _open(tester, answer: const Err(Unreachable()));

    expect(seerr.count('trending'), greaterThan(0));
    expect(find.text('Trending now'), findsNothing);
    expect(find.textContaining('Trending'), findsNothing);
    expect(find.byIcon(Icons.error_outline), findsNothing);
    expect(find.byType(MaterialBanner), findsNothing);
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Night Show'), findsWidgets);
    expect(find.text('Your services'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('hides titles that are held or requested', (tester) async {
    final (home, _) = await _open(tester);

    for (final held in [
      'Owned Show',
      'Partly Show',
      'Waiting Show',
      'Busy Show',
    ]) {
      expect(find.text(held, skipOffstage: false), findsNothing);
    }
    expect(tester.widgetList(find.byType(PosterCard)).length, greaterThan(0));
    await _finish(tester, home);
  });

  testWidgets('leaves out the rail when every title is held', (tester) async {
    final (home, _) = await _open(
      tester,
      titles: [
        title(3, name: 'Owned Show', availability: Availability.available),
        title(5, name: 'Waiting Show', availability: Availability.pending),
      ],
    );

    expect(find.text('Trending now'), findsNothing);
    expect(find.text('Owned Show', skipOffstage: false), findsNothing);
    expect(find.text('Waiting Show', skipOffstage: false), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('sits after the library rails and before the services', (
    tester,
  ) async {
    final (home, _) = await _open(tester);

    final order = [
      _top(tester, 'Tonight'),
      _top(tester, 'Coming soon'),
      _top(tester, 'Recently added'),
      _top(tester, 'Trending now'),
      _top(tester, 'Your services'),
    ];
    expect(order, [...order]..sort());
    expect(find.byType(ServicesStrip), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('does not displace Tonight', (tester) async {
    final (home, _) = await _open(tester);

    expect(_top(tester, 'Tonight'), lessThan(_top(tester, 'Trending now')));
    expect(find.text('Night Show'), findsWidgets);
    await _finish(tester, home);
  });

  testWidgets('sits after the music rails', (tester) async {
    final (home, _) = await _open(tester, music: true);

    expect(find.text('New music'), findsOneWidget);
    expect(find.text('Music coming soon'), findsOneWidget);
    final order = [
      _top(tester, 'New music'),
      _top(tester, 'Music coming soon'),
      _top(tester, 'Trending now'),
      _top(tester, 'Your services'),
    ];
    expect(order, [...order]..sort());
    await _finish(tester, home);
  });

  testWidgets('on a quiet day sits under the quiet lines and above the '
      'services', (tester) async {
    final (home, _) = await _open(tester, library: false);

    expect(find.text('A quiet day'), findsOneWidget);
    final order = [
      _top(tester, 'A quiet day'),
      _top(tester, 'Trending now'),
      _top(tester, 'Your services'),
    ];
    expect(order, [...order]..sort());
    await _finish(tester, home);
  });

  testWidgets('with two services the first one is read and shown', (
    tester,
  ) async {
    final other = FakeSeerr();
    other.pages[DiscoveryCategory.trending] = pageOf([
      title(70, name: 'Other Show'),
    ]);
    final (home, seerr) = await _open(tester, other: other);

    expect(_card('Fresh Show'), findsOneWidget);
    expect(find.text('Other Show', skipOffstage: false), findsNothing);
    expect(
      find.text('Trending on Requests. Not picked for you.'),
      findsOneWidget,
    );
    expect(seerr.count('trending'), 1);
    expect(other.count('trending'), 0);

    await _pull(tester);

    expect(seerr.count('trending'), 2);
    expect(other.count('trending'), 0);
    expect(find.text('Other Show', skipOffstage: false), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('a failed read after a good one keeps the posters and says '
      'when they were read', (tester) async {
    final (home, seerr) = await _open(tester);
    final rail = _railOf('Trending now');
    expect(
      find.descendant(of: rail, matching: find.textContaining('Read at')),
      findsNothing,
    );

    seerr.pages[DiscoveryCategory.trending] = const Err(Unreachable());
    await _pull(tester);

    expect(_card('Fresh Show'), findsOneWidget);
    expect(
      find.descendant(
        of: _railOf('Trending now'),
        matching: find.textContaining('Read at'),
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.error_outline), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('a read older than 15 minutes says when it was read', (
    tester,
  ) async {
    final (home, seerr) = await _open(tester);
    expect(
      find.descendant(
        of: _railOf('Trending now'),
        matching: find.textContaining('Read at'),
      ),
      findsNothing,
    );

    seerr.gate = Completer<void>();
    home.now = noon.add(const Duration(minutes: 20));
    unawaited(
      tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(_card('Fresh Show'), findsOneWidget);
    expect(
      find.descendant(
        of: _railOf('Trending now'),
        matching: find.textContaining('Read at'),
      ),
      findsOneWidget,
    );
    seerr.gate!.complete();
    await tester.pumpAndSettle();
    await _finish(tester, home);
  });

  testWidgets('a failed rail that is read again shows the skeleton, then the '
      'posters', (tester) async {
    final semantics = tester.ensureSemantics();
    final (home, seerr) = await _open(tester, answer: const Err(Unreachable()));
    expect(find.text('Trending now'), findsNothing);

    seerr.pages[DiscoveryCategory.trending] = pageOf(_fresh());
    seerr.gate = Completer<void>();
    unawaited(
      tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.bySemanticsLabel('Loading Trending now'), findsOneWidget);
    expect(find.text('Trending now'), findsOneWidget);
    seerr.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Loading Trending now'), findsNothing);
    expect(_card('Fresh Show'), findsOneWidget);
    semantics.dispose();
    await _finish(tester, home);
  });

  testWidgets('reloading Trending does not read it when Home never built '
      'the rail', (tester) async {
    final standalone = FakeSeerr();
    final module = _SeerrModule(standalone);
    final probe = await HomeHarness.start(
      tester,
      now: noon,
      offers: _offers,
      extra: [module],
    );
    await probe.app.add(module, 'Requests');
    late WidgetRef captured;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appServicesProvider.overrideWithValue(probe.app.services)],
        child: Consumer(
          builder: (context, ref, _) {
            captured = ref;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await settle(tester);

    await reloadTrending(captured);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(standalone.asked, isEmpty);
    await probe.app.stop(tester);
  });

  testWidgets('See all opens Discover', (tester) async {
    final (home, _) = await _open(tester);

    final seeAll = find.descendant(
      of: _railOf('Trending now'),
      matching: find.widgetWithText(TextButton, 'See all'),
    );
    expect(seeAll, findsOneWidget);
    await tester.ensureVisible(seeAll);
    await tester.tap(seeAll);
    await tester.pumpAndSettle();

    expect(location(tester), '/discover');
    await _finish(tester, home);
  });

  testWidgets('a poster opens the title page', (tester) async {
    final (home, _) = await _open(tester);

    await tester.tap(_card('Fresh Film'));
    await tester.pumpAndSettle();

    expect(location(tester), startsWith('/instances/'));
    expect(location(tester), endsWith('/seerr/items/title-2'));
    await _finish(tester, home);
  });

  testWidgets('pull to refresh reads Trending again', (tester) async {
    final (home, seerr) = await _open(tester);
    final before = seerr.count('trending');
    expect(before, 1);

    await _pull(tester);

    expect(seerr.count('trending'), greaterThan(before));
    await _finish(tester, home);
  });

  testWidgets('does not read Trending again when Discover just read it', (
    tester,
  ) async {
    final (home, seerr) = await _open(tester);
    expect(seerr.count('trending'), 1);

    await tester.tap(find.text('Discover').last);
    await tester.pumpAndSettle();
    expect(find.text('Popular movies'), findsOneWidget);
    expect(seerr.count('popularMovies'), 1);
    await tester.tap(find.text('Home').last);
    await tester.pumpAndSettle();

    expect(seerr.count('trending'), 1);
    expect(find.text('Trending now'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('reads each poster as title, kind, year and place', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final (home, _) = await _open(tester);

    expect(
      find.bySemanticsLabel(RegExp(r'^Fresh Show, Series.*2024.*1 of 2$')),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(find.text('Trending now')),
      isSemantics(label: 'Trending now', isHeader: true),
    );
    semantics.dispose();
    await _finish(tester, home);
  });

  testWidgets('every target in the rail is at least 48 dp', (tester) async {
    final (home, _) = await _open(tester);

    final rail = _railOf('Trending now');
    final seeAll = find.descendant(
      of: rail,
      matching: find.widgetWithText(TextButton, 'See all'),
    );
    expect(tester.getSize(seeAll).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(seeAll).width, greaterThanOrEqualTo(48));
    for (final name in ['Fresh Show', 'Fresh Film']) {
      final size = tester.getSize(_card(name));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }
    await expectAccessible(tester);
    await _finish(tester, home);
  });

  testWidgets('with artwork on a poster requests a real image', (tester) async {
    final (home, _) = await _open(tester);

    expect(_realImages(tester), greaterThan(0));
    await _finish(tester, home);
  });

  testWidgets('with artwork off titles show as text and no image is '
      'requested', (tester) async {
    final (home, _) = await _open(tester, artwork: false);

    expect(_realImages(tester), 0);
    expect(_card('Fresh Show'), findsOneWidget);
    expect(
      find.descendant(
        of: _card('Fresh Show'),
        matching: find.byType(ArtworkPlaceholder),
      ),
      findsOneWidget,
    );
    await _finish(tester, home);
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('fits 320 dp from 100% to 300% text and is accessible, '
        '$name', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      final (home, _) = await _open(
        tester,
        size: const Size(320, 14000),
        trueBlack: black,
        titles: [
          title(
            1,
            name: 'A Very Long Trending Title That Must Wrap Over Lines',
            poster: _poster('one'),
          ),
          title(2, name: 'Fresh Film', type: DiscoveryMediaType.movie),
        ],
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(find.text('Trending now'));
        expectTextFits(find.textContaining('Trending on Requests'));
        expectTextFits(
          find.textContaining('A Very Long Trending', skipOffstage: false),
        );
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      semantics.dispose();
      await _finish(tester, home);
    });
  }

  group('a Trending poster as a Hero', () {
    Finder heroIn(String name) => find.descendant(
      of: _card(name),
      matching: find.byType(Hero, skipOffstage: false),
      skipOffstage: false,
    );

    Future<void> flight(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('is a plain poster until it is tapped', (tester) async {
      final (home, _) = await _open(tester);

      expect(find.byType(Hero), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('carries the tag of the Seerr title header when tapped', (
      tester,
    ) async {
      final (home, _) = await _open(tester);

      await tester.tap(_card('Fresh Show'));
      await flight(tester);

      expect(heroIn('Fresh Show'), findsOneWidget);
      expect(tester.widget<Hero>(heroIn('Fresh Show')).tag, (
        'title-poster',
        DiscoveryMediaType.series,
        1,
      ));
      expect(heroIn('Fresh Film'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      await _finish(tester, home);
    });

    testWidgets('is not a Hero with Remove animations on', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final (home, _) = await _open(tester);

      await tester.tap(_card('Fresh Show'));
      await flight(tester);

      expect(heroIn('Fresh Show'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      await _finish(tester, home);
    });

    testWidgets('is not a Hero with artwork off', (tester) async {
      final (home, _) = await _open(tester, artwork: false);

      await tester.tap(_card('Fresh Show'));
      await flight(tester);

      expect(heroIn('Fresh Show'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      await _finish(tester, home);
    });

    testWidgets('is not a Hero without a picture to fly', (tester) async {
      final (home, _) = await _open(tester);

      await tester.tap(_card('Fresh Film'));
      await flight(tester);

      expect(heroIn('Fresh Film'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      await _finish(tester, home);
    });

    for (final scale in [1.0, 3.0]) {
      testWidgets('flies without an error at text $scale', (tester) async {
        final (home, _) = await _open(tester, textScale: scale);

        await tester.ensureVisible(_card('Fresh Show'));
        await tester.pump();
        await tester.tap(_card('Fresh Show'));
        await flight(tester);

        expect(heroIn('Fresh Show'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _finish(tester, home);
      });
    }
  });

  group('Not for me', () {
    HiddenTitle hidden(int id, String name) => HiddenTitle(
      serviceId: 'requests',
      mediaType: DiscoveryMediaType.series,
      tmdbId: id,
      title: name,
    );

    testWidgets('leaves a hidden title out of Trending now', (tester) async {
      final (home, _) = await _open(tester);
      expect(_card('Fresh Show'), findsOneWidget);

      await home.app.services.preferences.saveHiddenTitles(
        await home.app.activeProfile,
        [hidden(1, 'Fresh Show')],
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Fresh Show', skipOffstage: false), findsNothing);
      expect(_card('Fresh Film'), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('the whole rail leaves when every title is hidden', (
      tester,
    ) async {
      final (home, _) = await _open(
        tester,
        titles: [title(1, name: 'Fresh Show')],
      );
      expect(find.text('Trending now'), findsOneWidget);

      await home.app.services.preferences.saveHiddenTitles(
        await home.app.activeProfile,
        [hidden(1, 'Fresh Show')],
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Trending now'), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('a long press offers it, and it leaves with an Undo', (
      tester,
    ) async {
      final (home, _) = await _open(tester);

      await tester.ensureVisible(_card('Fresh Show'));
      await tester.longPress(_card('Fresh Show'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Not for me'));
      await tester.pumpAndSettle();

      expect(find.text('Hidden: Fresh Show'), findsOneWidget);
      expect(find.text('Fresh Show', skipOffstage: false), findsNothing);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(_card('Fresh Show'), findsOneWidget);
      await _finish(tester, home);
    });
  });
}

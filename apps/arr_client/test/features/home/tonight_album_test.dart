library;

import 'package:arr_client/features/home/tonight_pick.dart';
import 'package:arr_client/features/home/tonight_sheet.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart' show FakeModule;
import '../../text_fits.dart';
import 'services_strip_test.dart' show location, noon;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.library,
};

const _title = 'Daft Punk - Discovery';

List<MediaImage> _cover(String name) => [
  MediaImage(
    type: MediaImageType.cover,
    remoteUrl: Uri.parse('https://images.invalid/$name-cover.jpg'),
  ),
];

void _arrived(HomeHarness home, {DateTime? at, String title = _title}) =>
    home.imported(
      'Music',
      title,
      at ?? DateTime(2026, 11, 26, 9),
      id: 11,
      images: _cover('disc'),
    );

Future<HomeHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3600),
  bool trueBlack = false,
  bool artwork = true,
  ArtworkSpy? spy,
  void Function(HomeHarness home)? seed,
  Map<String, FakeModule> extra = const {},
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    size: size,
    offers: _offers,
    names: const ['Music'],
    category: ModuleCategory.music,
    itemKind: MediaKind.album,
    extra: [...extra.values],
  );
  for (final MapEntry(:key, :value) in extra.entries) {
    await home.app.add(value, key);
  }
  (seed ?? _arrived)(home);
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(tester, trueBlack: trueBlack, overrides: [?spy?.override]);
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  return home;
}

Future<void> _finish(WidgetTester tester, HomeHarness home) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await home.app.stop(tester);
}

Finder _scrollable() => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

Finder _openAlbum() => find.widgetWithText(FilledButton, 'Open album');

Finder _more() => find.widgetWithText(TextButton, 'More picks');

Finder _inHero(Finder inner) =>
    find.descendant(of: find.byType(TonightHero), matching: inner);

void main() {
  testWidgets('an album that arrived today is the hero, with its cover, '
      'name, reason and one action to open it', (tester) async {
    final spy = ArtworkSpy();
    final home = await _open(tester, spy: spy);

    expect(_inHero(find.text(_title)), findsOneWidget);
    expect(_inHero(find.text('Arrived today')), findsOneWidget);
    expect(find.text('Open title'), findsNothing);
    expect(tester.getSize(_openAlbum()).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(_more()).height, greaterThanOrEqualTo(48));
    expect(
      spy.served,
      contains(Uri.parse('https://images.invalid/disc-cover.jpg')),
    );
    expect(_inHero(find.byType(ImageFiltered)), findsOneWidget);
    final cover = _inHero(find.byType(ArtworkPoster));
    expect(cover, findsOneWidget);
    final size = tester.getSize(
      find.ancestor(of: cover, matching: find.byType(SizedBox)).first,
    );
    expect(size.width, size.height);
    expect(size.width, greaterThanOrEqualTo(200));
    expect(find.text('Play'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('the action opens the album page', (tester) async {
    final home = await _open(tester);

    await tester.tap(_openAlbum());
    await tester.pumpAndSettle();

    expect(location(tester), '/instances/${home.ids['Music']}/item');
    await _finish(tester, home);
  });

  testWidgets('the same day gives the same album every time it is built', (
    tester,
  ) async {
    void seed(HomeHarness home) {
      _arrived(home);
      home.imported(
        'Music',
        'Other - Record',
        DateTime(2026, 11, 26, 8),
        id: 12,
      );
    }

    final first = await _open(tester, seed: seed);
    final one = tester.widget<TonightHero>(find.byType(TonightHero)).pick.title;
    await _finish(tester, first);

    final second = await _open(tester, seed: seed);
    expect(
      tester.widget<TonightHero>(find.byType(TonightHero)).pick.title,
      one,
    );
    await _finish(tester, second);
  });

  testWidgets('yesterday is said as yesterday, and what is older says its '
      'days', (tester) async {
    final home = await _open(
      tester,
      seed: (home) => home
        ..imported('Music', 'A - Late', DateTime(2026, 11, 25, 22), id: 1)
        ..imported('Music', 'B - Old', DateTime(2026, 11, 22, 10), id: 2),
    );

    expect(_inHero(find.text('Arrived yesterday')), findsOneWidget);
    await tester.tap(_more());
    await tester.pumpAndSettle();
    expect(find.text('Added 4 days ago'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('an album out this week with every track on disk is a pick, '
      'in words that fit the day', (tester) async {
    final home = await _open(
      tester,
      seed: (home) => home.premiere(
        'Music',
        'C - Soon',
        DateTime(2026, 11, 29),
        id: 5,
        kind: CalendarDateKind.releaseDate,
        state: ItemState.downloaded,
        images: _cover('soon'),
      ),
    );

    expect(_inHero(find.text('C - Soon')), findsOneWidget);
    expect(
      _inHero(find.text('Out this week, all tracks downloaded')),
      findsOneWidget,
    );
    expect(find.textContaining('Airs tonight'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('an album that is not all on disk is never offered', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) {
        for (final (id, state) in [
          (1, ItemState.missing),
          (2, ItemState.partial),
          (3, ItemState.downloading),
          (4, ItemState.unreleased),
        ]) {
          home.premiere(
            'Music',
            'X - $id',
            DateTime(2026, 11, 27),
            id: id,
            kind: CalendarDateKind.releaseDate,
            state: state,
          );
        }
      },
    );

    expect(find.byType(TonightHero), findsNothing);
    expect(find.textContaining('Out this week'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('with artwork off the cover is the album icon and no image is '
      'given or built', (tester) async {
    final spy = ArtworkSpy();
    final home = await _open(tester, spy: spy, artwork: false);

    expect(spy.served, isEmpty);
    expect(find.byType(Image, skipOffstage: false), findsNothing);
    expect(find.byType(ImageFiltered, skipOffstage: false), findsNothing);
    expect(_inHero(find.byIcon(Icons.album_outlined)), findsOneWidget);
    expect(_inHero(find.text(_title)), findsOneWidget);
    expect(_openAlbum(), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('no cover leaves the placeholder and asks for nothing', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final home = await _open(
      tester,
      spy: spy,
      seed: (home) =>
          home.imported('Music', 'D - Plain', DateTime(2026, 11, 26, 9), id: 7),
    );

    expect(spy.asked, isEmpty);
    expect(_inHero(find.byIcon(Icons.album_outlined)), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('old data keeps the album with a Read at stamp', (tester) async {
    final home = await _open(tester);
    expect(find.textContaining('Read at'), findsNothing);

    home.server('Music').failure = const Unreachable();
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(_inHero(find.text(_title)), findsOneWidget);
    expect(_inHero(find.textContaining('Read at')), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('a failed read that left nothing shows no album and says so', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) {
        _arrived(home);
        home.server('Music').failure = const Unreachable();
      },
    );

    expect(find.byType(TonightHero), findsNothing);
    expect(find.textContaining('could not read every service'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('is built once and the rails below stay lazy', (tester) async {
    final home = await _open(
      tester,
      size: const Size(320, 500),
      seed: (home) {
        for (var id = 1; id <= 40; id++) {
          home.imported(
            'Music',
            'Artist - Album $id',
            DateTime(2026, 11, 26, 8).subtract(Duration(minutes: id)),
            id: 100 + id,
          );
        }
      },
    );

    expect(find.byType(TonightHero, skipOffstage: false), findsOneWidget);
    expect(
      tester.widgetList(find.byType(PosterCard, skipOffstage: false)).length,
      lessThan(20),
    );
    await _finish(tester, home);
  });

  testWidgets('the first screen at 320 by 640 shows both buttons under the '
      'quiet lines', (tester) async {
    final home = await _open(
      tester,
      size: const Size(320, 640),
      extra: {
        'Attic': FakeModule('attic', offers: {CapabilityKind.health})
          ..failure = const Unreachable(),
        'Cellar': FakeModule('cellar', offers: {CapabilityKind.health})
          ..failure = const AuthFailed(),
      },
    );

    expect(find.text('Attic is not reachable'), findsOneWidget);
    expect(find.textContaining('Sign in again'), findsWidgets);
    for (final button in [_openAlbum(), _more()]) {
      final rect = tester.getRect(button);
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(640));
      expect(rect.height, greaterThanOrEqualTo(48));
    }
    await _finish(tester, home);
  });

  group('picker', () {
    Future<HomeHarness> openSheet(
      WidgetTester tester, {
      void Function(HomeHarness home)? seed,
    }) async {
      final home = await _open(tester, seed: seed);
      await tester.tap(_more());
      await tester.pumpAndSettle();
      return home;
    }

    testWidgets('has a Music choice and lists the album as a square cover '
        'with its reason and state in words', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await openSheet(tester);

      expect(find.byType(TonightSheet), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'All'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Music'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Music'));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('$_title, Arrived today, Downloaded'),
        findsOneWidget,
      );
      final thumb = tester.getSize(
        find
            .descendant(
              of: find.byType(TonightSheet),
              matching: find.byType(ArtworkPoster),
            )
            .first,
      );
      expect(thumb.width, thumb.height);
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('Movies and Series leave the album out, and an empty Music '
        'says nothing new arrived without inventing a pick', (tester) async {
      final home = await openSheet(
        tester,
        seed: (home) {
          home
            ..premiere(
              'Music',
              'Old - Record',
              DateTime(2026, 11, 20),
              id: 3,
              kind: CalendarDateKind.releaseDate,
              state: ItemState.downloaded,
            )
            ..imported('Music', 'Gone - Old', DateTime(2026, 11, 10), id: 4);
          home
              .server('Music')
              .imports
              .add(
                ImportedItem(
                  title: 'Fresh Film',
                  importedAt: DateTime(2026, 11, 26, 9).toUtc(),
                  itemRef: ItemRef(
                    instanceId: home.ids['Music']!,
                    kind: MediaKind.movie,
                    remoteId: 90,
                  ),
                ),
              );
        },
      );

      await tester.tap(find.widgetWithText(ChoiceChip, 'Music'));
      await tester.pumpAndSettle();
      expect(find.text('Nothing new arrived this week'), findsWidgets);
      expect(find.text('Old - Record'), findsNothing);
      expect(find.text('Gone - Old'), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('Movies hides the album', (tester) async {
      final home = await openSheet(tester);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Movies'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(TonightSheet),
          matching: find.text(_title),
        ),
        findsNothing,
      );
      expect(find.text('Nothing new arrived this week'), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('artwork off asks for no image in the sheet either', (
      tester,
    ) async {
      final spy = ArtworkSpy();
      final home = await _open(tester, spy: spy, artwork: false);
      await tester.tap(_more());
      await tester.pumpAndSettle();

      expect(spy.served, isEmpty);
      expect(find.byType(Image, skipOffstage: false), findsNothing);
      await _finish(tester, home);
    });
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('the album hero fits 320 dp from 100% to 300% text and is '
        'accessible, $name', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        size: const Size(320, 3600),
        trueBlack: black,
        seed: (home) => _arrived(
          home,
          title: 'A Very Long Artist Name - An Even Longer Album Title Here',
        ),
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(
          find.textContaining('A Very Long Artist', skipOffstage: false),
        );
        expectTextFits(find.text('Arrived today'));
        expect(tester.getSize(_openAlbum()).height, greaterThanOrEqualTo(48));
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      semantics.dispose();
      await _finish(tester, home);
    });
  }
}

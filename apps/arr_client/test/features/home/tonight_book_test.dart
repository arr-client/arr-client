library;

import 'package:arr_client/features/home/tonight_pick.dart';
import 'package:arr_client/features/home/tonight_sheet.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import 'services_strip_test.dart' show location, noon;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.library,
};

const _title = 'Frank Herbert - Dune';

List<MediaImage> _cover(String name) => [
  MediaImage(
    type: MediaImageType.cover,
    remoteUrl: Uri.parse('https://images.invalid/$name-cover.jpg'),
  ),
];

void _arrived(HomeHarness home, {DateTime? at, String title = _title}) =>
    home.imported(
      'Books',
      title,
      at ?? DateTime(2026, 11, 26, 9),
      id: 11,
      images: _cover('dune'),
    );

Future<HomeHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3600),
  bool trueBlack = false,
  bool artwork = true,
  ArtworkSpy? spy,
  void Function(HomeHarness home)? seed,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    size: size,
    offers: _offers,
    names: const ['Books'],
    category: ModuleCategory.books,
    itemKind: MediaKind.book,
  );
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

Finder _openBook() => find.widgetWithText(FilledButton, 'Open book');

Finder _more() => find.widgetWithText(TextButton, 'More picks');

Finder _inHero(Finder inner) =>
    find.descendant(of: find.byType(TonightHero), matching: inner);

void main() {
  testWidgets('a book that arrived today is the hero, with a large cover, '
      'title, reason and one action to open it', (tester) async {
    final spy = ArtworkSpy();
    final home = await _open(tester, spy: spy);

    expect(_inHero(find.text(_title)), findsOneWidget);
    expect(_inHero(find.text('Arrived today')), findsOneWidget);
    expect(find.text('Open title'), findsNothing);
    expect(find.text('Open album'), findsNothing);
    expect(tester.getSize(_openBook()).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(_more()).height, greaterThanOrEqualTo(48));
    expect(
      spy.served,
      contains(Uri.parse('https://images.invalid/dune-cover.jpg')),
    );
    expect(_inHero(find.byType(ImageFiltered)), findsOneWidget);
    final cover = _inHero(find.byType(ArtworkPoster));
    expect(cover, findsOneWidget);
    final size = tester.getSize(
      find.ancestor(of: cover, matching: find.byType(SizedBox)).first,
    );
    expect(size.height, closeTo(size.width * 1.5, 0.01));
    expect(size.width, greaterThanOrEqualTo(120));
    expect(find.textContaining('read'), findsNothing);
    expect(find.text('Play'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('the action opens the book page', (tester) async {
    final home = await _open(tester);

    await tester.tap(_openBook());
    await tester.pumpAndSettle();

    expect(location(tester), '/instances/${home.ids['Books']}/item');
    await _finish(tester, home);
  });

  testWidgets('yesterday is said as yesterday and anything older is not a '
      'pick', (tester) async {
    final home = await _open(
      tester,
      seed: (home) => home
        ..imported('Books', 'A - Late', DateTime(2026, 11, 25, 22), id: 1)
        ..imported('Books', 'B - Old', DateTime(2026, 11, 23, 10), id: 2),
    );

    expect(_inHero(find.text('Arrived yesterday')), findsOneWidget);
    await tester.tap(_more());
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(TonightSheet),
        matching: find.text('B - Old'),
      ),
      findsNothing,
    );
    await _finish(tester, home);
  });

  testWidgets('a downloaded book out this week is a pick, one that is not '
      'downloaded is never offered', (tester) async {
    final home = await _open(
      tester,
      seed: (home) {
        home
          ..premiere(
            'Books',
            'C - Soon',
            DateTime(2026, 11, 29),
            id: 5,
            kind: CalendarDateKind.releaseDate,
            state: ItemState.downloaded,
            images: _cover('soon'),
          )
          ..premiere(
            'Books',
            'D - Missing',
            DateTime(2026, 11, 28),
            id: 6,
            kind: CalendarDateKind.releaseDate,
          );
      },
    );

    expect(_inHero(find.text('C - Soon')), findsOneWidget);
    expect(_inHero(find.text('Out this week, downloaded')), findsOneWidget);
    await tester.tap(_more());
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(TonightSheet),
        matching: find.text('D - Missing'),
      ),
      findsNothing,
    );
    await _finish(tester, home);
  });

  testWidgets('with artwork off the cover is the book icon and no image is '
      'given or built', (tester) async {
    final spy = ArtworkSpy();
    final home = await _open(tester, spy: spy, artwork: false);

    expect(spy.served, isEmpty);
    expect(find.byType(Image, skipOffstage: false), findsNothing);
    expect(find.byType(ImageFiltered, skipOffstage: false), findsNothing);
    expect(_inHero(find.byIcon(Icons.book_outlined)), findsOneWidget);
    expect(_openBook(), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('old data keeps the book with a Read at stamp', (tester) async {
    final home = await _open(tester);
    expect(find.textContaining('Read at'), findsNothing);

    home.server('Books').failure = const Unreachable();
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(_inHero(find.text(_title)), findsOneWidget);
    expect(_inHero(find.textContaining('Read at')), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('a failed read that left nothing shows no book and says so', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) {
        _arrived(home);
        home.server('Books').failure = const Unreachable();
      },
    );

    expect(find.byType(TonightHero), findsNothing);
    expect(find.textContaining('could not read every service'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('the first screen at 320 by 640 shows both buttons', (
    tester,
  ) async {
    final home = await _open(tester, size: const Size(320, 640));

    for (final button in [_openBook(), _more()]) {
      final rect = tester.getRect(button);
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(640));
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

    testWidgets('has a Books choice that lists the book with its reason and '
        'state in words', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await openSheet(tester);

      expect(find.widgetWithText(ChoiceChip, 'Books'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Books'));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('$_title, Arrived today, Downloaded'),
        findsOneWidget,
      );
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('an empty Books choice says nothing new arrived and offers '
        'to show everything', (tester) async {
      final home = await openSheet(
        tester,
        seed: (home) {
          home.imported('Books', 'Gone - Old', DateTime(2026, 11, 10), id: 4);
          home
              .server('Books')
              .imports
              .add(
                ImportedItem(
                  title: 'Fresh Film',
                  importedAt: DateTime(2026, 11, 26, 9).toUtc(),
                  itemRef: ItemRef(
                    instanceId: home.ids['Books']!,
                    kind: MediaKind.movie,
                    remoteId: 90,
                  ),
                ),
              );
        },
      );

      await tester.tap(find.widgetWithText(ChoiceChip, 'Books'));
      await tester.pumpAndSettle();
      expect(find.text('Nothing new arrived this week'), findsWidgets);
      expect(
        find.descendant(
          of: find.byType(TonightSheet),
          matching: find.text('Gone - Old'),
        ),
        findsNothing,
      );
      expect(find.text('Show everything'), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('Movies hides the book', (tester) async {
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
    testWidgets('the book hero fits 320 dp from 100% to 300% text and is '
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
          title: 'A Very Long Author Name - An Even Longer Book Title Here',
        ),
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(
          find.textContaining('A Very Long Author', skipOffstage: false),
        );
        expectTextFits(find.text('Arrived today'));
        expect(tester.getSize(_openBook()).height, greaterThanOrEqualTo(48));
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      semantics.dispose();
      await _finish(tester, home);
    });
  }
}

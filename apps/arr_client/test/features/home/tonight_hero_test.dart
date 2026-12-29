library;

import 'package:arr_client/features/home/tonight_pick.dart';
import 'package:arr_client/features/home/tonight_sheet.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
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
  CapabilityKind.wanted,
  CapabilityKind.library,
  CapabilityKind.lookup,
  CapabilityKind.history,
};

List<MediaImage> _art(String name) => [
  MediaImage(
    type: MediaImageType.fanart,
    remoteUrl: Uri.parse('https://images.invalid/$name-fanart.jpg'),
  ),
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

void _seed(HomeHarness home) {
  home
    ..airing('Films', 'Night Show', DateTime(2026, 11, 26, 20, 30))
    ..imported(
      'Films',
      'Fresh Film',
      DateTime(2026, 11, 26, 9),
      id: 3,
      images: _art('fresh'),
    )
    ..imported('Films', 'Last Night Film', DateTime(2026, 11, 25, 22), id: 4);
}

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
    extra: [...extra.values],
  );
  for (final MapEntry(:key, :value) in extra.entries) {
    await home.app.add(value, key);
  }
  (seed ?? _seed)(home);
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

double _top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text).first).dy;

Finder _openButton() => find.widgetWithText(FilledButton, 'Open title');

Finder _more() => find.widgetWithText(TextButton, 'More picks');

void main() {
  testWidgets('opens on one pick with its true reason, above the rails', (
    tester,
  ) async {
    final home = await _open(tester);

    expect(find.byType(TonightHero), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(TonightHero),
        matching: find.text('Fresh Film'),
      ),
      findsOneWidget,
    );
    expect(find.text('Arrived today'), findsWidgets);
    expect(find.text('Night Show'), findsWidgets);
    expect(
      tester.getTopLeft(find.byType(TonightHero)).dy,
      lessThan(_top(tester, 'Tonight')),
    );
    await _finish(tester, home);
  });

  testWidgets('the action is 48 dp tall and opens the title', (tester) async {
    final home = await _open(tester);

    expect(tester.getSize(_openButton()).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(_more()).height, greaterThanOrEqualTo(48));
    await tester.tap(_openButton());
    await tester.pumpAndSettle();

    expect(location(tester), '/instances/${home.ids['Films']}/item');
    await _finish(tester, home);
  });

  testWidgets('the same day gives the same pick every time it is built', (
    tester,
  ) async {
    final first = await _open(tester);
    final one = tester.widget<TonightHero>(find.byType(TonightHero)).pick.title;
    await _finish(tester, first);

    final second = await _open(tester);
    expect(
      tester.widget<TonightHero>(find.byType(TonightHero)).pick.title,
      one,
    );
    await _finish(tester, second);
  });

  testWidgets('a downloaded episode of today leads and says it is downloaded', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) {
        _seed(home);
        home.airing(
          'Shows',
          'Ready Show',
          DateTime(2026, 11, 26, 8),
          id: 9,
          state: ItemState.downloaded,
        );
      },
    );

    expect(
      tester.widget<TonightHero>(find.byType(TonightHero)).pick.title,
      'Ready Show',
    );
    expect(find.text('New episode, downloaded'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('what is not downloaded is never called available', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) =>
          home.airing('Films', 'Night Show', DateTime(2026, 11, 26, 20, 30)),
    );

    expect(find.textContaining('Airs tonight at'), findsOneWidget);
    expect(find.textContaining('not downloaded yet'), findsOneWidget);
    expect(find.textContaining('Downloaded'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('no hero when nothing is known, and no invented pick on a '
      'failed read', (tester) async {
    final empty = await _open(tester, seed: (home) {});
    expect(find.byType(TonightHero), findsNothing);
    expect(_openButton(), findsNothing);
    expect(find.text('A quiet day'), findsOneWidget);
    await _finish(tester, empty);

    final failed = await _open(
      tester,
      seed: (home) {
        _seed(home);
        home.server('Films').failure = const Unreachable();
        home.server('Shows').failure = const Unreachable();
      },
    );
    expect(find.byType(TonightHero), findsNothing);
    expect(find.textContaining('could not read every service'), findsOneWidget);
    expect(find.text('Your services'), findsOneWidget);
    await _finish(tester, failed);
  });

  testWidgets('old data keeps the hero with a Read at stamp', (tester) async {
    final home = await _open(tester);
    expect(find.textContaining('Read at'), findsNothing);

    home.server('Films').failure = const Unreachable();
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.byType(TonightHero), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(TonightHero),
        matching: find.textContaining('Read at'),
      ),
      findsOneWidget,
    );
    await _finish(tester, home);
  });

  testWidgets('shows the backdrop when artwork is on', (tester) async {
    final spy = ArtworkSpy();
    final home = await _open(tester, spy: spy);

    expect(
      spy.served,
      contains(Uri.parse('https://images.invalid/fresh-fanart.jpg')),
    );
    await _finish(tester, home);
  });

  testWidgets('with artwork off the hero is typographic and no image is '
      'requested for it', (tester) async {
    final spy = ArtworkSpy();
    final home = await _open(tester, spy: spy, artwork: false);

    expect(spy.served, isEmpty);
    expect(find.byType(Image, skipOffstage: false), findsNothing);
    expect(
      find.descendant(
        of: find.byType(TonightHero),
        matching: find.text('Fresh Film'),
      ),
      findsOneWidget,
    );
    expect(_openButton(), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('is built once and the rails below stay lazy', (tester) async {
    final home = await _open(
      tester,
      size: const Size(320, 500),
      seed: (home) {
        for (var id = 1; id <= 40; id++) {
          home.imported(
            'Films',
            'Import $id',
            DateTime(2026, 11, 25, 18).subtract(Duration(hours: id)),
            id: 200 + id,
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

  testWidgets('keeps the sign-in lines and the services strip', (tester) async {
    final home = await _open(
      tester,
      seed: (home) {
        _seed(home);
        home.server('Shows').failure = const Unreachable();
      },
    );

    expect(find.byType(TonightHero), findsOneWidget);
    expect(find.text('Your services'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('the first screen at 320 by 640 shows both buttons with the '
      'quiet lines above', (tester) async {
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
    for (final button in [_openButton(), _more()]) {
      final rect = tester.getRect(button);
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(640));
      expect(rect.height, greaterThanOrEqualTo(48));
    }
    expect(
      tester.getTopLeft(find.text('Attic is not reachable')).dy,
      lessThan(tester.getTopLeft(find.byType(TonightHero)).dy),
    );
    await _finish(tester, home);
  });

  testWidgets('the sheet at 300% text and 320 dp scrolls, reaches every pick '
      'and Something else, takes focus and is dismissed', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final home = await _open(
      tester,
      size: const Size(320, 640),
      seed: (home) {
        for (var id = 1; id <= 8; id++) {
          home.imported(
            'Films',
            'Pick $id',
            DateTime(2026, 11, 26, id),
            id: id,
          );
        }
      },
    );
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.scrollUntilVisible(_more(), 200, scrollable: _scrollable());
    await tester.ensureVisible(_more());
    await tester.pump();
    await tester.tap(_more());
    await tester.pumpAndSettle();
    expect(find.byType(TonightSheet), findsOneWidget);

    final inSheet = find.descendant(
      of: find.byType(TonightSheet),
      matching: find.byType(Scrollable),
    );
    final sheetScroll = inSheet.first;
    final shown = [for (var i = 8; i >= 3; i--) 'Pick $i'];
    for (final title in shown) {
      await tester.scrollUntilVisible(
        find.descendant(
          of: find.byType(TonightSheet),
          matching: find.text(title),
        ),
        100,
        scrollable: sheetScroll,
      );
      expect(tester.takeException(), isNull);
    }
    final else_ = find.widgetWithText(FilledButton, 'Something else');
    await tester.scrollUntilVisible(else_, 100, scrollable: sheetScroll);
    expect(tester.getSize(else_).height, greaterThanOrEqualTo(48));
    expect(tester.getRect(else_).bottom, lessThanOrEqualTo(640));

    await tester.tap(else_);
    await tester.pumpAndSettle();
    expect(find.byType(TonightSheet), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final focused = FocusManager.instance.primaryFocus;
    expect(focused, isNotNull);
    expect(
      focused!.context!.findAncestorWidgetOfExactType<TonightSheet>(),
      isNotNull,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(TonightSheet), findsNothing);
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

    testWidgets('opens from More picks with a heading and downloaded titles', (
      tester,
    ) async {
      final home = await openSheet(tester);

      expect(find.byType(TonightSheet), findsOneWidget);
      expect(find.text('What to watch, hear or read tonight'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(TonightSheet),
          matching: find.text('Fresh Film'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(TonightSheet),
          matching: find.text('Night Show'),
        ),
        findsNothing,
      );
      expect(find.text('Downloaded'), findsWidgets);
      await _finish(tester, home);
    });

    testWidgets('turning downloaded only off lists what is coming, in words', (
      tester,
    ) async {
      final home = await openSheet(tester);

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(TonightSheet),
          matching: find.text('Night Show'),
        ),
        findsOneWidget,
      );
      expect(find.text('Not downloaded yet'), findsWidgets);
      expect(find.byIcon(Icons.schedule), findsWidgets);
      await _finish(tester, home);
    });

    testWidgets('the kind choice filters and Something else steps on', (
      tester,
    ) async {
      final home = await openSheet(tester);
      final sheet = find.byType(TonightSheet);
      String lead() => tester
          .widgetList<Text>(
            find.descendant(of: sheet, matching: find.byType(Text)),
          )
          .map((text) => text.data)
          .firstWhere(
            (text) => text == 'Fresh Film' || text == 'Last Night Film',
          )!;

      expect(lead(), 'Fresh Film');
      await tester.tap(find.widgetWithText(FilledButton, 'Something else'));
      await tester.pumpAndSettle();
      expect(lead(), 'Last Night Film');

      await tester.tap(find.widgetWithText(ChoiceChip, 'Series'));
      await tester.pumpAndSettle();
      expect(find.text('Nothing new arrived this week'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Something else'), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('an empty answer says so, and offers to show everything', (
      tester,
    ) async {
      final home = await openSheet(tester);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Series'));
      await tester.pumpAndSettle();
      final clear = find.widgetWithText(TextButton, 'Show everything');
      expect(clear, findsOneWidget);
      expect(tester.getSize(clear).height, greaterThanOrEqualTo(48));
      await tester.tap(clear);
      await tester.pumpAndSettle();

      expect(find.text('Nothing new arrived this week'), findsNothing);
      expect(find.text('Night Show'), findsWidgets);
      await _finish(tester, home);
    });

    testWidgets('a suggestion opens its title', (tester) async {
      final home = await openSheet(tester);

      await tester.tap(
        find.descendant(
          of: find.byType(TonightSheet),
          matching: find.text('Fresh Film'),
        ),
      );
      await tester.pumpAndSettle();

      expect(location(tester), '/instances/${home.ids['Films']}/item');
      await _finish(tester, home);
    });

    testWidgets('reads each suggestion as title, why and state', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final home = await openSheet(tester);

      expect(
        find.bySemanticsLabel('Fresh Film, Arrived today, Downloaded'),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(find.text('What to watch, hear or read tonight')),
        isSemantics(
          label: 'What to watch, hear or read tonight',
          isHeader: true,
        ),
      );
      semantics.dispose();
      await _finish(tester, home);
    });
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('the hero fits 320 dp from 100% to 300% text and is '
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
        seed: (home) => home.imported(
          'Films',
          'A Very Long Hero Title That Must Wrap Over Several Lines Of Text',
          DateTime(2026, 11, 26, 9),
          id: 9,
          images: _art('long'),
        ),
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(
          find.textContaining('A Very Long Hero', skipOffstage: false),
        );
        expectTextFits(find.text('Arrived today'));
        expect(tester.getSize(_openButton()).height, greaterThanOrEqualTo(48));
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      semantics.dispose();
      await _finish(tester, home);
    });
  }
}

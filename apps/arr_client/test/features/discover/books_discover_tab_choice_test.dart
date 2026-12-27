library;

import 'dart:ui' show Tristate;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../text_fits.dart';
import '../home/services_strip_test.dart' show noon;
import '../home/support.dart';
import 'book_discover_support.dart';
import 'books_discover_tab_mix_test.dart' show BooksModule;
import 'music_support.dart';

Finder get _segmented => find
    .ancestor(of: find.byType(ChoiceChip).first, matching: find.byType(Wrap))
    .first;

Finder _segment(String label) => find.ancestor(
  of: find.descendant(of: _segmented, matching: find.text(label)),
  matching: find.byType(ChoiceChip),
);

Future<HomeHarness> _open(
  WidgetTester tester, {
  required Size size,
  bool trueBlack = false,
}) async {
  final books = BooksModule();
  final home = await HomeHarness.start(
    tester,
    now: noon,
    names: const ['Music'],
    size: size,
    category: ModuleCategory.music,
    itemKind: MediaKind.artist,
    offers: offers,
    extra: [books],
  );
  home.server('Music').library = MusicDiscoverLibrary()
    ..items = [
      singer(home.ids['Music']!, 1, 'Air', genres: ['Electronic']),
    ];
  await home.app.add(books, 'Reads');
  await home.pump(tester, trueBlack: trueBlack);
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Discover'),
    ),
  );
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  return home;
}

Future<void> _close(WidgetTester tester, HomeHarness home) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await home.app.stop(tester);
}

void main() {
  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('the Music and Books choice fits 320 dp from 100% to 300% '
        'text and is accessible, $name', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        size: const Size(320, 1400),
        trueBlack: black,
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expect(_segmented, findsOneWidget);
        expectTextFits(
          find.descendant(
            of: find.byType(ChoiceChip),
            matching: find.byType(Text),
          ),
        );
        expectTextFits(
          find.descendant(of: _segmented, matching: find.text('Music')),
        );
        expectTextFits(
          find.descendant(of: _segmented, matching: find.text('Books')),
        );
        final box = tester.getRect(_segmented);
        expect(box.left, greaterThanOrEqualTo(0));
        expect(box.right, lessThanOrEqualTo(320));
      }
      await expectAccessibleThroughout(
        tester,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      semantics.dispose();
      await _close(tester, home);
    });
  }

  for (final scale in [1.0, 2.0, 3.0]) {
    testWidgets('the choice is on the first screen of a 320 x 640 phone at '
        '${(scale * 100).round()}% text', (tester) async {
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final home = await _open(tester, size: const Size(320, 640));
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final box = tester.getRect(_segmented);
      expect(tester.takeException(), isNull);
      expect(box.top, greaterThanOrEqualTo(0));
      expect(box.bottom, lessThanOrEqualTo(640));
      expect(box.left, greaterThanOrEqualTo(0));
      expect(box.right, lessThanOrEqualTo(320));
      await _close(tester, home);
    });
  }

  testWidgets('exactly one segment is selected and both are 48 dp tall', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(tester, size: const Size(320, 1400));

    bool selected(String label) =>
        tester.getSemantics(_segment(label)).flagsCollection.isSelected ==
        Tristate.isTrue;

    expect(selected('Music'), isTrue);
    expect(selected('Books'), isFalse);
    expect(tester.getSize(_segment('Music')).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(_segment('Books')).height, greaterThanOrEqualTo(48));

    await tester.tap(_segment('Books'));
    await tester.pumpAndSettle();

    expect(selected('Music'), isFalse);
    expect(selected('Books'), isTrue);
    semantics.dispose();
    await _close(tester, home);
  });
}

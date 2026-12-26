library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import '../home/services_strip_test.dart' show noon;
import '../home/support.dart';
import 'book_discover_support.dart';

DateTime _ago(int days) => DateTime.utc(noon.year, noon.month, noon.day - days);

List<MediaImage> _cover(String name) => [
  MediaImage(
    type: MediaImageType.cover,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

BookShelfLibrary booksLibrary(String id) {
  final library = BookShelfLibrary(
    items: [
      bookOf(
        1,
        instanceId: id,
        title: 'Wayfarers One',
        hasFile: true,
        series: 'Wayfarers',
        genres: ['Fantasy'],
        added: DateTime.utc(2026, 1, 1),
        released: _ago(400),
      ),
      bookOf(
        2,
        instanceId: id,
        title: 'Wayfarers Two',
        series: 'Wayfarers',
        genres: ['Fantasy'],
        added: DateTime.utc(2026, 1, 2),
        released: _ago(300),
        images: _cover('wayfarers2'),
      ),
      bookOf(
        41,
        instanceId: id,
        author: 5,
        title: 'Fresh Ink',
        state: ItemState.unmonitored,
        monitored: false,
        released: _ago(10),
        genres: ['An Extremely Long Genre Name That Must Wrap'],
        images: _cover('fresh'),
      ),
    ],
  );
  library.series[1] = [
    seriesOf(1, 'Wayfarers', [(1, 1, '1'), (2, 2, '2')]),
  ];
  return library;
}

Finder _destination(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Future<HomeHarness> _openTab(
  WidgetTester tester, {
  Size size = const Size(400, 3600),
  bool artwork = true,
  bool trueBlack = false,
  ArtworkSpy? spy,
  void Function(BookShelfLibrary library)? seed,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    names: const ['Books'],
    size: size,
    category: ModuleCategory.books,
    itemKind: MediaKind.book,
    offers: offers,
  );
  final library = booksLibrary(home.ids['Books']!);
  seed?.call(library);
  home.server('Books').library = library;
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(tester, trueBlack: trueBlack, overrides: [?spy?.override]);
  await tester.tap(_destination('Discover'));
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  return home;
}

void main() {
  testWidgets('a Readarr service with no Seerr gets a Discover tab of the '
      'books rails', (tester) async {
    final home = await _openTab(tester);

    expect(find.text('Browse'), findsOneWidget);
    expect(find.text('Next in your series'), findsOneWidget);
    expect(find.text('New from your authors'), findsOneWidget);
    expect(find.text('Wayfarers Two', skipOffstage: false), findsWidgets);
    expect(find.textContaining('Discover needs a Seerr'), findsNothing);
    await finish(tester, home);
  });

  testWidgets('with no books and no Seerr there is no Discover tab', (
    tester,
  ) async {
    final home = await HomeHarness.start(
      tester,
      now: DateTime(2026, 12, 24, 12),
      names: const ['Films'],
    );
    await home.pump(tester);

    expect(_destination('Discover'), findsNothing);
    await home.app.stop(tester);
  });

  testWidgets('a failed read of the books says so with Retry in the tab', (
    tester,
  ) async {
    late BookShelfLibrary library;
    final home = await _openTab(
      tester,
      seed: (value) {
        library = value..failure = const Unreachable();
      },
    );

    expect(
      find.text(
        'Your books could not be read, so there is nothing to suggest.',
      ),
      findsOneWidget,
    );
    expect(find.byType(ReadStamp), findsNothing);
    final reads = library.listed;

    library.failure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(library.listed, reads + 1);
    expect(find.text('Next in your series'), findsOneWidget);
    await finish(tester, home);
  });

  testWidgets('a saved copy of the books shows Read at in the tab and turns '
      'Search and Monitor off', (tester) async {
    final home = await _openTab(
      tester,
      seed: (library) {
        library
          ..cached = Cached([
            ...library.items,
          ], fetchedAt: DateTime.utc(2026, 11, 24, 8, 30))
          ..failure = const Unreachable();
      },
    );

    expect(find.byType(ReadStamp), findsWidgets);
    expect(find.textContaining('Read at'), findsWidgets);
    expect(find.textContaining('Search and Monitor are off'), findsOneWidget);
    expect(find.text('Retry'), findsWidgets);
    await finish(tester, home);
  });

  testWidgets('while the books are read the tab shows placeholders with a '
      'spoken label, then the rails', (tester) async {
    final semantics = tester.ensureSemantics();
    final gate = Completer<void>();
    final home = await HomeHarness.start(
      tester,
      now: noon,
      names: const ['Books'],
      category: ModuleCategory.books,
      itemKind: MediaKind.book,
      offers: offers,
    );
    home.server('Books').library = booksLibrary(home.ids['Books']!)
      ..gate = gate;
    await home.pump(tester);
    await tester.tap(_destination('Discover'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.bySemanticsLabel('Reading your books'), findsWidgets);
    expect(find.byType(PosterCard), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Reading your books'), findsNothing);
    expect(find.byType(PosterCard), findsWidgets);
    semantics.dispose();
    await finish(tester, home);
  });

  testWidgets('with artwork on the tab asks the loader for a cover', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final home = await _openTab(tester, spy: spy);

    expect(
      spy.served,
      contains(Uri.parse('https://images.invalid/wayfarers2.jpg')),
    );
    await finish(tester, home);
  });

  testWidgets('with artwork off the tab asks for no image and builds none', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final home = await _openTab(tester, spy: spy, artwork: false);

    expect(find.byType(PosterCard), findsWidgets);
    expect(spy.served, isEmpty);
    expect(find.byType(Image, skipOffstage: false), findsNothing);
    await finish(tester, home);
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('the tab fits 320 dp from 100% to 300% text and is '
        'accessible, $name', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      final home = await _openTab(
        tester,
        size: const Size(320, 1400),
        trueBlack: black,
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(find.text('Next in your series'));
        expectTextFits(
          find.textContaining('An Extremely Long Genre', skipOffstage: false),
        );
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
      await finish(tester, home);
    });
  }
}

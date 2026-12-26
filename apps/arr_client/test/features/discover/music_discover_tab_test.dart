library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import '../home/support.dart';
import 'music_support.dart';

List<MediaImage> _cover(String name) => [
  MediaImage(
    type: MediaImageType.cover,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

void _seed(MusicOpened opened) {
  final id = opened.id;
  opened.library.items = [
    singer(id, 1, 'Air', genres: ['Electronic']),
    singer(
      id,
      2,
      'Boards of Canada',
      genres: ['Electronic', 'An Extremely Long Genre Name That Must Wrap'],
    ),
  ];
  opened.library.albums = [
    record(
      id,
      11,
      'Talkie Walkie',
      artistId: 1,
      artist: 'Air',
      released: DateTime.utc(2004, 1, 27),
      images: _cover('talkie'),
    ),
  ];
}

Finder _destination(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Future<MusicOpened> _openTab(
  WidgetTester tester, {
  Size size = const Size(400, 3600),
  bool artwork = true,
  bool trueBlack = false,
  ArtworkSpy? spy,
  Completer<void>? gate,
  void Function(MusicOpened opened)? seed,
}) async {
  final opened = await openMusicDiscover(
    tester,
    size: size,
    artwork: artwork,
    trueBlack: trueBlack,
    spy: spy,
    seed: seed ?? _seed,
    shortcut: false,
  );
  opened.library.gate = gate;
  await tester.tap(_destination('Discover'));
  if (gate == null) await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  return opened;
}

void main() {
  testWidgets('a music service with no Seerr gets a Discover tab of the '
      'music rails', (tester) async {
    final opened = await _openTab(tester);

    expect(find.text('Browse'), findsOneWidget);
    expect(find.text('Search for an artist to add'), findsOneWidget);
    expect(find.text('Air - Talkie Walkie', skipOffstage: false), findsWidgets);
    expect(find.text('Electronic', skipOffstage: false), findsWidgets);
    expect(find.textContaining('Discover needs a Seerr'), findsNothing);
    await finishMusic(tester, opened);
  });

  testWidgets('with no music and no Seerr there is no Discover tab', (
    tester,
  ) async {
    final home = await HomeHarness.start(
      tester,
      now: DateTime(2026, 12, 24, 12),
      names: const ['Films'],
    );
    await home.pump(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(_destination('Discover'), findsNothing);
    await home.app.stop(tester);
  });

  testWidgets('a failed read of the albums says so with Retry in the tab', (
    tester,
  ) async {
    final opened = await _openTab(
      tester,
      seed: (opened) {
        _seed(opened);
        opened.library.albumsFailure = const Unreachable();
      },
    );

    expect(find.text('Retry', skipOffstage: false), findsWidgets);
    await finishMusic(tester, opened);
  });

  testWidgets('a failed read of the artists says so with Retry in the tab', (
    tester,
  ) async {
    final opened = await _openTab(
      tester,
      seed: (opened) {
        _seed(opened);
        opened.library.failure = const Unreachable();
      },
    );

    expect(find.text('Retry', skipOffstage: false), findsWidgets);
    expect(find.byType(ReadStamp), findsNothing);
    await finishMusic(tester, opened);
  });

  testWidgets('a saved list of artists shows a Read at stamp in the tab', (
    tester,
  ) async {
    final opened = await _openTab(
      tester,
      seed: (opened) {
        _seed(opened);
        opened.library.failure = const Unreachable();
        opened.library.cached = Cached(
          List<LibraryItem>.of(opened.library.items),
          fetchedAt: DateTime(2026, 11, 20, 9, 30),
        );
      },
    );

    expect(find.byType(ReadStamp), findsWidgets);
    expect(find.textContaining('Monitor is off'), findsOneWidget);
    await finishMusic(tester, opened);
  });

  testWidgets('with artwork on the tab asks the loader for a cover', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final opened = await _openTab(tester, spy: spy);

    expect(
      spy.served,
      contains(Uri.parse('https://images.invalid/talkie.jpg')),
    );
    await finishMusic(tester, opened);
  });

  testWidgets('with artwork off the tab asks for no image and builds none', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final opened = await _openTab(tester, spy: spy, artwork: false);

    expect(spy.served, isEmpty);
    expect(find.byType(Image, skipOffstage: false), findsNothing);
    expect(find.byType(ArtworkPlaceholder), findsWidgets);
    await finishMusic(tester, opened);
  });

  testWidgets('while the artists are read the tab says Loading genres and '
      'shows blocks, then the genres', (tester) async {
    final semantics = tester.ensureSemantics();
    final gate = Completer<void>();
    final opened = await _openTab(tester, gate: gate);

    expect(find.bySemanticsLabel('Loading genres'), findsOneWidget);
    expect(find.text('Electronic', skipOffstage: false), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Loading genres'), findsNothing);
    expect(find.text('Electronic', skipOffstage: false), findsWidgets);
    semantics.dispose();
    await finishMusic(tester, opened);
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
      final opened = await _openTab(
        tester,
        size: const Size(320, 3600),
        trueBlack: black,
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(find.text('Search for an artist to add'));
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
      await finishMusic(tester, opened);
    });
  }
}

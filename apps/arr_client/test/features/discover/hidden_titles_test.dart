library;

import 'dart:io';

import 'package:arr_client/features/discover/discover_hero.dart';
import 'package:arr_client/features/discover/discover_rail_view.dart';
import 'package:core/core.dart';
import 'package:drift/drift.dart'
    show ApplyInterceptor, QueryExecutor, QueryInterceptor;
import 'package:drift/native.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart' show settle;
import '../../text_fits.dart';
import '../home/support.dart' show ArtworkSpy;
import 'support.dart' show film;
import 'tab_support.dart';

final _noon = DateTime(2026, 12, 24, 12);

const _movie = DiscoveryMediaType.movie;

const _poster = 'https://images.invalid/plain.jpg';

const _drama = DiscoveryFacet(
  kind: DiscoveryFacetKind.genre,
  id: 18,
  name: 'Drama',
);

const _trending = 'Trending';
const _popular = 'Popular movies';
const _top = 'Top rated movies';
const _genre = 'Drama movies';
const _because = 'Because you have these movies';

const _rails = [_trending, _popular, _top, _genre, _because];

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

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

void _expectWhole(Finder text) {
  expectTextFits(text);
  for (final element in text.evaluate()) {
    final paragraph = element.renderObject;
    if (paragraph is! RenderParagraph) continue;
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: '"${paragraph.text.toPlainText()}" is cut off by a line limit',
    );
  }
}

class _Writes extends QueryInterceptor {
  var failing = false;

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (failing && statement.contains('view_preferences')) {
      throw StateError('unwritable');
    }
    return executor.runInsert(statement, args);
  }
}

void _seed(TabSeerr seerr) {
  seerr
    ..ranks = true
    ..pages[DiscoveryCategory.trending] = tabPage([
      entry(4, 'Plain Film', poster: 'plain'),
      entry(5, 'Plain Show', type: DiscoveryMediaType.series),
      entry(6, 'Third Film'),
    ])
    ..pages[DiscoveryCategory.popularMovies] = tabPage([
      entry(4, 'Plain Film', poster: 'plain'),
      entry(8, 'Popular Pick'),
    ])
    ..rankedPages[(_movie, DiscoveryOrder.topRated)] = tabPage([
      entry(4, 'Plain Film', poster: 'plain'),
      entry(9, 'Top Pick', rating: 8.8),
    ])
    ..genreAnswers[_movie] = const Ok([_drama])
    ..browsed[18] = tabPage([
      entry(4, 'Plain Film', poster: 'plain'),
      entry(10, 'Drama Pick'),
    ])
    ..related_[100] = tabPage([
      entry(4, 'Plain Film', poster: 'plain'),
      entry(11, 'Seed Pick'),
    ]);
}

HiddenTitle _hidden(
  String service,
  int id,
  String name, {
  DiscoveryMediaType type = _movie,
  String? poster,
}) => HiddenTitle(
  serviceId: service,
  mediaType: type,
  tmdbId: id,
  title: name,
  year: 2024,
  poster: poster,
);

Future<TabHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 6400),
  List<(int, String)> hidden = const [],
  DiscoveryMediaType hiddenType = _movie,
  void Function(TabSeerr seerr)? seed,
  double textScale = 1,
  bool trueBlack = false,
  bool artwork = true,
  bool rtl = false,
  List<Override> overrides = const [],
  QueryExecutor? database,
}) async {
  final library = FakeLibrary();
  final home = await TabHarness.start(
    tester,
    size: size,
    seed: seed ?? _seed,
    database: database,
    libraries: [
      (name: 'Radarr', category: ModuleCategory.movies, library: library),
    ],
  );
  library.items = [
    film(
      home.libraryIds['Radarr']!,
      1,
      'Owned One',
      tmdb: 100,
      year: 2020,
      genres: ['Drama'],
    ),
  ];
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  final profile = await home.app.activeProfile;
  await home.app.services.preferences.saveHiddenTitles(profile, [
    for (final (id, name) in hidden)
      _hidden(home.instanceId, id, name, type: hiddenType, poster: _poster),
  ]);
  await home.pump(
    tester,
    overrides: overrides,
    now: _noon,
    textScale: textScale,
    trueBlack: trueBlack,
    rtl: rtl,
  );
  return home;
}

Finder _rail(String title) => find.byWidgetPredicate(
  (widget) => widget is PosterRail && widget.title == title,
  skipOffstage: false,
);

List<String> _names(WidgetTester tester, String title) => [
  for (final card in tester.widgetList<PosterCard>(
    find.descendant(
      of: _rail(title),
      matching: find.byType(PosterCard, skipOffstage: false),
    ),
  ))
    card.title,
];

Finder _railCard(String rail, String title) => find.descendant(
  of: _rail(rail),
  matching: find.ancestor(
    of: find.text(title, skipOffstage: false),
    matching: find.byType(PosterCard, skipOffstage: false),
  ),
);

Future<void> _longPress(WidgetTester tester, Finder card) async {
  await tester.ensureVisible(card);
  await tester.pump();
  await tester.longPress(card);
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 400));
}

Finder _sheetButton(String label) => find.descendant(
  of: find.byType(BottomSheet),
  matching: find.widgetWithText(OutlinedButton, label),
);

Future<void> _tapSheet(WidgetTester tester, String label) async {
  await tester.ensureVisible(_sheetButton(label));
  await tester.pump();
  await tester.tap(_sheetButton(label));
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _hide(WidgetTester tester, String rail, String title) async {
  await _longPress(tester, _railCard(rail, title).first);
  await _tapSheet(tester, 'Not for me');
}

Future<List<HiddenTitle>> _stored(TabHarness home) async =>
    home.app.services.preferences.hiddenTitles(await home.app.activeProfile);

void main() {
  group('the choice', () {
    testWidgets('every rail shows the title until it is hidden', (
      tester,
    ) async {
      final home = await _open(tester);

      for (final rail in _rails) {
        expect(_names(tester, rail), contains('Plain Film'), reason: rail);
      }
      await home.stop(tester);
    });

    testWidgets('Not for me on a Trending poster takes the title out of every '
        'rail, says so, and keeps what else is there', (tester) async {
      final home = await _open(tester);

      await _hide(tester, _trending, 'Plain Film');

      expect(find.text('Hidden: Plain Film'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);
      for (final rail in _rails) {
        expect(_names(tester, rail), isNot(contains('Plain Film')));
      }
      expect(_names(tester, _trending), ['Plain Show', 'Third Film']);
      expect(_names(tester, _popular), ['Popular Pick']);
      expect(_names(tester, _top), ['Top Pick']);
      expect(_names(tester, _genre), ['Drama Pick']);
      expect(_names(tester, _because), ['Seed Pick']);
      final kept = await _stored(home);
      expect(kept.single.tmdbId, 4);
      expect(kept.single.mediaType, _movie);
      expect(kept.single.title, 'Plain Film');
      expect(kept.single.serviceId, home.instanceId);
      expect(kept.single.poster, 'https://images.invalid/plain.jpg');
      await home.stop(tester);
    });

    testWidgets('hiding a series leaves the film with the same number', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seed: (seerr) {
          _seed(seerr);
          seerr.pages[DiscoveryCategory.trending] = tabPage([
            entry(4, 'Plain Film'),
            entry(4, 'Plain Show', type: DiscoveryMediaType.series),
          ]);
        },
      );

      await _hide(tester, _trending, 'Plain Show');

      expect(_names(tester, _trending), ['Plain Film']);
      await home.stop(tester);
    });

    testWidgets('Undo within the snackbar brings the poster back in the same '
        'place and forgets the choice', (tester) async {
      final home = await _open(tester);

      await _hide(tester, _trending, 'Plain Show');
      expect(_names(tester, _trending), ['Plain Film', 'Third Film']);
      await tester.tap(find.text('Undo'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));

      expect(_names(tester, _trending), [
        'Plain Film',
        'Plain Show',
        'Third Film',
      ]);
      expect(await _stored(home), isEmpty);
      await home.stop(tester);
    });

    testWidgets('the snackbar goes away by itself and the choice stays', (
      tester,
    ) async {
      final home = await _open(tester);

      await _hide(tester, _popular, 'Plain Film');
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Hidden: Plain Film'), findsNothing);
      expect(find.text('Undo'), findsNothing);
      expect((await _stored(home)).single.tmdbId, 4);
      await home.stop(tester);
    });

    testWidgets('says so when it cannot be written, and hides nothing', (
      tester,
    ) async {
      final writes = _Writes();
      final home = await _open(
        tester,
        database: NativeDatabase.memory().interceptWith(writes),
      );

      writes.failing = true;
      await _hide(tester, _trending, 'Plain Film');

      expect(
        find.text('Could not keep this on the device. Try again.'),
        findsOneWidget,
      );
      expect(find.text('Undo'), findsNothing);
      expect(_names(tester, _trending), contains('Plain Film'));
      await home.stop(tester);
    });

    testWidgets('a title hidden earlier is gone from the first frame of every '
        'rail', (tester) async {
      final home = await _open(tester, hidden: [(4, 'Plain Film')]);

      for (final rail in _rails) {
        expect(_names(tester, rail), isNot(contains('Plain Film')));
      }
      expect(find.text('Plain Film'), findsNothing);
      await home.stop(tester);
    });

    testWidgets('a rail with nothing left leaves the page without an empty '
        'note', (tester) async {
      final home = await _open(
        tester,
        hidden: [(8, 'Popular Pick'), (4, 'Plain Film')],
      );

      expect(_rail(_popular), findsNothing);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is DiscoverRailEmpty && widget.title == _popular,
          skipOffstage: false,
        ),
        findsNothing,
      );
      await home.stop(tester);
    });
  });

  group('each rail leaves a hidden title out by itself', () {
    for (final rail in _rails) {
      testWidgets(rail, (tester) async {
        final home = await _open(tester, hidden: [(4, 'Plain Film')]);

        expect(_rail(rail), findsOneWidget);
        expect(_names(tester, rail), isNot(contains('Plain Film')));
        expect(_names(tester, rail), isNotEmpty);
        await home.stop(tester);
      });
    }

    testWidgets('the Discover header leaves a hidden title out', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seed: (seerr) {
          _seed(seerr);
          seerr.pages[DiscoveryCategory.trending] = tabPage([
            entry(4, 'Plain Film', poster: 'plain', backdrop: 'back'),
          ]);
        },
      );
      expect(
        find.descendant(
          of: find.byType(DiscoverHero),
          matching: find.text('Plain Film'),
        ),
        findsWidgets,
      );
      await home.stop(tester);

      final other = await _open(
        tester,
        hidden: [(4, 'Plain Film')],
        seed: (seerr) {
          _seed(seerr);
          seerr.pages[DiscoveryCategory.trending] = tabPage([
            entry(4, 'Plain Film', poster: 'plain', backdrop: 'back'),
          ]);
        },
      );
      expect(
        find.descendant(
          of: find.byType(DiscoverHero),
          matching: find.text('Plain Film'),
        ),
        findsNothing,
      );
      await other.stop(tester);
    });
  });

  group('the quick sheet', () {
    testWidgets('offers Not for me with a note, a tooltip and a spoken name', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(tester);

      await _longPress(tester, _railCard(_trending, 'Plain Film'));

      expect(_sheetButton('Not for me'), findsOneWidget);
      expect(
        find.text(
          'Stops this title coming back in suggestions. Kept on this device '
          'only.',
        ),
        findsOneWidget,
      );
      expect(find.byTooltip('Not for me, Plain Film'), findsOneWidget);
      expect(find.bySemanticsLabel('Not for me, Plain Film'), findsOneWidget);
      semantics.dispose();
      await home.stop(tester);
    });

    testWidgets('is not offered on Saved for later', (tester) async {
      final home = await _open(tester);
      await home.app.services.preferences.saveSavedTitles(
        await home.app.activeProfile,
        [
          SavedTitle(
            serviceId: home.instanceId,
            mediaType: _movie,
            tmdbId: 4,
            title: 'Plain Film',
            year: 2024,
          ),
        ],
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await _longPress(tester, _railCard('Saved for later', 'Plain Film'));

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Open page'),
        ),
        findsOneWidget,
      );
      expect(_sheetButton('Not for me'), findsNothing);
      await home.stop(tester);
    });

    testWidgets('the button is 48 dp by 48 dp and padded', (tester) async {
      final home = await _open(tester);

      await _longPress(tester, _railCard(_trending, 'Plain Film'));

      final size = tester.getSize(_sheetButton('Not for me'));
      expect(size.height, greaterThanOrEqualTo(48));
      final button = tester.widget<OutlinedButton>(_sheetButton('Not for me'));
      expect(button.style?.tapTargetSize, MaterialTapTargetSize.padded);
      expect(button.style?.minimumSize?.resolve({}), const Size(48, 48));
      await home.stop(tester);
    });

    testWidgets('is reachable and activated with the keyboard', (tester) async {
      final home = await _open(tester);

      await _longPress(tester, _railCard(_trending, 'Plain Film'));
      final label = find.descendant(
        of: _sheetButton('Not for me'),
        matching: find.text('Not for me'),
      );
      final node = Focus.of(tester.element(label));
      expect(node.canRequestFocus, isTrue);
      node.requestFocus();
      await tester.pump();
      expect(node.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Hidden: Plain Film'), findsOneWidget);
      await home.stop(tester);
    });
  });

  group('artwork', () {
    testWidgets('off asks for no picture at all while hiding', (tester) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        artwork: false,
        hidden: [(5, 'Plain Show')],
        hiddenType: DiscoveryMediaType.series,
        overrides: [spy.override],
      );

      await _hide(tester, _trending, 'Plain Film');

      expect(_names(tester, _trending), ['Third Film']);
      expect(_realImages(tester), 0);
      expect(spy.served, isEmpty);
      expect(counter.clients, 0);
      await home.stop(tester);
    });

    testWidgets('on does ask for the picture, so the check above can fail', (
      tester,
    ) async {
      final spy = ArtworkSpy();
      final home = await _open(tester, overrides: [spy.override]);

      expect(spy.asked, contains(Uri.parse(_poster)));
      expect(_realImages(tester), greaterThan(0));
      await home.stop(tester);
    });
  });

  group('sizes', () {
    for (final scale in [1.0, 1.5, 2.0, 3.0]) {
      for (final mode in ['light and dark', 'true black']) {
        testWidgets('the sheet at 320 dp and ${scale * 100}% text in $mode '
            'fits and is accessible', (tester) async {
          final semantics = tester.ensureSemantics();
          final home = await _open(
            tester,
            size: const Size(320, 640),
            textScale: scale,
            trueBlack: mode == 'true black',
          );

          await _longPress(tester, _railCard(_trending, 'Plain Film'));
          await tester.ensureVisible(_sheetButton('Not for me'));
          await tester.pump();

          expect(tester.takeException(), isNull);
          final size = tester.getSize(_sheetButton('Not for me'));
          expect(size.height, greaterThanOrEqualTo(48));
          expect(size.width, greaterThanOrEqualTo(48));
          _expectWhole(
            find.descendant(
              of: _sheetButton('Not for me'),
              matching: find.text('Not for me'),
            ),
          );
          _expectWhole(
            find.text(
              'Stops this title coming back in suggestions. Kept on this '
              'device only.',
            ),
          );
          await expectAccessibleThroughout(
            tester,
            scrollable: find
                .descendant(
                  of: find.byType(BottomSheet),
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

    testWidgets('the sheet works right to left', (tester) async {
      final home = await _open(
        tester,
        size: const Size(320, 640),
        textScale: 2,
        rtl: true,
      );

      await _longPress(tester, _railCard(_trending, 'Plain Film'));
      await tester.ensureVisible(_sheetButton('Not for me'));
      await tester.pump();

      expect(tester.takeException(), isNull);
      final button = tester.getRect(_sheetButton('Not for me'));
      final icon = tester.getRect(
        find.descendant(
          of: _sheetButton('Not for me'),
          matching: find.byIcon(Icons.visibility_off_outlined),
        ),
      );
      final label = tester.getRect(
        find.descendant(
          of: _sheetButton('Not for me'),
          matching: find.text('Not for me'),
        ),
      );
      expect(icon.center.dx, greaterThan(label.center.dx));
      expect(button.contains(icon.center), isTrue);
      await tester.tap(_sheetButton('Not for me'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Hidden: Plain Film'), findsOneWidget);
      await home.stop(tester);
    });
  });
}

library;

import 'dart:io';

import 'package:arr_client/features/home/library_numbers_logic.dart';
import 'package:arr_client/features/statistics/totals_block.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../app/fake_library.dart';
import '../../text_fits.dart';
import 'services_strip_test.dart' show location, noon;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.library,
};

const _heading = 'Your library in numbers';

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

class _Library extends FakeLibrary {
  _Library() : super(items: <LibraryItem>[]);

  var saved = 0;

  @override
  ServiceResult<Cached<List<LibraryItem>>?> cachedList() {
    saved++;
    return super.cachedList();
  }
}

Movie _movie(
  String instance,
  int id,
  String title, {
  int? year,
  Duration? runtime = const Duration(minutes: 100),
  int size = 4000000000,
}) => Movie(
  ref: ItemRef(instanceId: instance, kind: MediaKind.movie, remoteId: id),
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.downloaded,
  year: year,
  runtime: runtime,
  hasFile: true,
  sizeOnDisk: size,
);

Series _series(
  String instance,
  int id,
  String title, {
  int seasons = 3,
  int size = 9000000000,
}) => Series(
  ref: ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: id),
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.downloaded,
  runtime: const Duration(minutes: 40),
  episodeFileCount: 20,
  seasonCount: seasons,
  sizeOnDisk: size,
);

Artist _artist(String instance, int id, String title, int albums) => Artist(
  ref: ItemRef(instanceId: instance, kind: MediaKind.artist, remoteId: id),
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.downloaded,
  albumCount: albums,
  sizeOnDisk: 2000000000,
);

void _hold(HomeHarness home, String name, List<LibraryItem> items) {
  final library = home.server(name).library..items.addAll(items);
  library.cached = Cached(items, fetchedAt: noon);
}

Future<HomeHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3600),
  List<String> names = const ['Films', 'Shows', 'Music'],
  double? textScale,
  bool trueBlack = false,
  bool rtl = false,
  DateTime? now,
  void Function(HomeHarness home)? seed,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: now ?? noon,
    names: names,
    size: size,
    offers: _offers,
  );
  seed?.call(home);
  await home.pump(tester, textScale: textScale, trueBlack: trueBlack, rtl: rtl);
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  return home;
}

void _everything(HomeHarness home, {int films = 3, int shows = 2}) {
  _hold(home, 'Films', [
    for (var i = 1; i <= films; i++)
      _movie(
        home.ids['Films']!,
        i,
        'Film $i',
        year: 1990 + i,
        runtime: const Duration(hours: 6),
      ),
  ]);
  _hold(home, 'Shows', [
    for (var i = 1; i <= shows; i++)
      _series(home.ids['Shows']!, i, 'Show $i', seasons: 3 + i),
  ]);
  _hold(home, 'Music', [
    _artist(home.ids['Music']!, 1, 'Band', 4),
    _artist(home.ids['Music']!, 2, 'Duo', 3),
  ]);
}

Future<void> _finish(WidgetTester tester, HomeHarness home) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await home.stop(tester);
}

Finder _card() => find.byKey(const ValueKey('library-numbers'));

Finder _scrollable() => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

double _lineHeight(WidgetTester tester, Finder text) {
  final paragraph = tester.renderObject<RenderParagraph>(text);
  final box = paragraph
      .getBoxesForSelection(
        TextSelection(
          baseOffset: 0,
          extentOffset: paragraph.text.toPlainText().length,
        ),
      )
      .first;
  return box.bottom - box.top;
}

void _expectNothingCut(WidgetTester tester) {
  final paragraphs = find.descendant(
    of: _card(),
    matching: find.byType(RichText),
  );
  expect(paragraphs, findsWidgets);
  for (final element in paragraphs.evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: '"${paragraph.text.toPlainText()}" is cut short',
    );
  }
}

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pump();
}

void main() {
  testWidgets(
    'shows a numeral per kind with a heading, the days and the size',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(tester, seed: _everything);
      await _reveal(tester, find.text(_heading));

      expect(find.text(_heading), findsOneWidget);
      expect(
        find.descendant(of: _card(), matching: find.text('Movies')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _card(), matching: find.text('Shows')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _card(), matching: find.text('Albums')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _card(), matching: find.text('Books')),
        findsNothing,
      );
      expect(
        find.descendant(of: _card(), matching: find.text('3')),
        findsWidgets,
      );
      expect(
        find.descendant(of: _card(), matching: find.text('7')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('library-numbers-watch')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('library-numbers-watch')))
            .data,
        'About 2 days of film and TV',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('library-numbers-size')))
            .data,
        '31.7 GiB on disk',
      );
      expect(
        find.byKey(const ValueKey('library-numbers-fact')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Movies: 3, On Films$')),
        findsOneWidget,
      );
      semantics.dispose();
      await _finish(tester, home);
    },
  );

  testWidgets('a single service shows only its numeral', (tester) async {
    final home = await _open(
      tester,
      names: const ['Films'],
      seed: (home) => _hold(home, 'Films', [
        _movie(home.ids['Films']!, 1, 'Film', year: 1927),
      ]),
    );
    await _reveal(tester, find.text(_heading));

    expect(
      find.descendant(of: _card(), matching: find.text('Movies')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _card(), matching: find.text('Shows')),
      findsNothing,
    );
    expect(
      find.descendant(of: _card(), matching: find.text('Albums')),
      findsNothing,
    );
    expect(find.textContaining('Oldest film: Film, 1927'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('has no card when no library was read', (tester) async {
    final home = await _open(tester);

    expect(_card(), findsNothing);
    expect(find.text(_heading), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('has no card for an empty library', (tester) async {
    final home = await _open(
      tester,
      seed: (home) => _hold(home, 'Films', const []),
    );

    expect(_card(), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('tapping Movies opens the statistics of that service', (
    tester,
  ) async {
    final home = await _open(tester, seed: _everything);
    await _reveal(tester, find.text(_heading));
    final movies = find.descendant(
      of: _card(),
      matching: find.widgetWithText(InkWell, 'Movies'),
    );

    await tester.ensureVisible(movies);
    await tester.pump();
    await tester.tap(movies);
    await tester.pumpAndSettle();

    expect(location(tester), '/services/${home.ids['Films']}/statistics');
    await _finish(tester, home);
  });

  testWidgets('tapping Shows and Albums opens their own services', (
    tester,
  ) async {
    final home = await _open(tester, seed: _everything);
    for (final (label, name) in [('Shows', 'Shows'), ('Albums', 'Music')]) {
      await _reveal(tester, find.text(_heading));
      final tile = find.descendant(
        of: _card(),
        matching: find.widgetWithText(InkWell, label),
      );
      await tester.ensureVisible(tile);
      await tester.pump();
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(location(tester), '/services/${home.ids[name]}/statistics');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
    }
    await _finish(tester, home);
  });

  testWidgets('two services of one kind add up and the tile names that', (
    tester,
  ) async {
    final home = await _open(
      tester,
      names: const ['Films', 'Shows'],
      seed: (home) {
        _hold(home, 'Films', [_movie(home.ids['Films']!, 1, 'One')]);
        _hold(home, 'Shows', [
          _movie(home.ids['Shows']!, 1, 'Two'),
          _movie(home.ids['Shows']!, 2, 'Three'),
        ]);
      },
    );
    await _reveal(tester, find.text(_heading));

    expect(
      find.descendant(of: _card(), matching: find.text('3')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _card(), matching: find.text('On 2 services')),
      findsOneWidget,
    );
    await _finish(tester, home);
  });

  testWidgets('says at least when a film has no runtime and gives no days '
      'when none has', (tester) async {
    final some = await _open(
      tester,
      seed: (home) => _hold(home, 'Films', [
        _movie(
          home.ids['Films']!,
          1,
          'Known',
          runtime: const Duration(hours: 30),
        ),
        _movie(home.ids['Films']!, 2, 'Unknown', runtime: null),
      ]),
    );
    await _reveal(tester, find.text(_heading));
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('library-numbers-watch')))
          .data,
      'At least 1 day of film and TV',
    );
    await _finish(tester, some);

    final none = await _open(
      tester,
      seed: (home) => _hold(home, 'Films', [
        _movie(home.ids['Films']!, 1, 'Unknown', runtime: null),
      ]),
    );
    await _reveal(tester, find.text(_heading));
    expect(find.byKey(const ValueKey('library-numbers-watch')), findsNothing);
    expect(find.textContaining('of film and TV'), findsNothing);
    await _finish(tester, none);
  });

  testWidgets('rounds hours up', (tester) async {
    final home = await _open(
      tester,
      seed: (home) => _hold(home, 'Films', [
        _movie(
          home.ids['Films']!,
          1,
          'Short',
          runtime: const Duration(minutes: 90),
        ),
      ]),
    );
    await _reveal(tester, find.text(_heading));

    expect(find.text('About 2 hours of film and TV'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('shows hours under a day', (tester) async {
    final home = await _open(
      tester,
      seed: (home) => _hold(home, 'Films', [
        _movie(
          home.ids['Films']!,
          1,
          'Short',
          runtime: const Duration(hours: 5),
        ),
      ]),
    );
    await _reveal(tester, find.text(_heading));

    expect(find.text('About 5 hours of film and TV'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('leaves the size out when a service reports none', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) {
        _hold(home, 'Films', [_movie(home.ids['Films']!, 1, 'Film')]);
        _hold(home, 'Shows', [_series(home.ids['Shows']!, 1, 'Show', size: 0)]);
      },
    );
    await _reveal(tester, find.text(_heading));

    expect(find.byKey(const ValueKey('library-numbers-size')), findsNothing);
    expect(find.byKey(const ValueKey('library-numbers-watch')), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('has no fun fact when the data has nothing to say', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) =>
          _hold(home, 'Films', [_movie(home.ids['Films']!, 1, 'Film')]),
    );
    await _reveal(tester, find.text(_heading));

    expect(find.byKey(const ValueKey('library-numbers-fact')), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('opening Home reads the saved libraries and never the network', (
    tester,
  ) async {
    final counting = _CountingHttp();
    HttpOverrides.global = counting;
    addTearDown(() => HttpOverrides.global = null);
    final saved = _Library();
    final home = await _open(
      tester,
      seed: (home) {
        home.server('Films').library = saved;
        _everything(home);
      },
    );
    await _reveal(tester, find.text(_heading));

    expect(_card(), findsOneWidget);
    expect(saved.saved, greaterThan(0));
    for (final name in ['Films', 'Shows', 'Music']) {
      expect(home.server(name).library.listed, 0, reason: name);
    }
    expect(counting.clients, 0);
    await _finish(tester, home);
  });

  testWidgets('sits above the services strip', (tester) async {
    final home = await _open(tester, seed: _everything);
    await tester.scrollUntilVisible(
      find.text('Your services'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(
      tester.getTopLeft(find.text(_heading)).dy,
      lessThan(tester.getTopLeft(find.text('Your services')).dy),
    );
    await _finish(tester, home);
  });

  for (final width in [360.0, 600.0, 1000.0, 1200.0]) {
    final margin = width < 600
        ? 16.0
        : width <= 840 + 48
        ? 24.0
        : (width - 840) / 2;
    for (final rtl in [false, true]) {
      testWidgets('the heading and the numerals start at the page edge, '
          '${width.round()} dp ${rtl ? 'right to left' : 'left to right'}', (
        tester,
      ) async {
        final home = await _open(
          tester,
          size: Size(width, 3600),
          rtl: rtl,
          seed: _everything,
        );
        await _reveal(tester, find.text(_heading));

        final view = tester.getRect(_scrollable());
        final heading = tester.getRect(find.text(_heading));
        final first = tester.getRect(
          find.descendant(of: _card(), matching: find.byType(InkWell)).first,
        );
        final fact = tester.getRect(
          find.byKey(const ValueKey('library-numbers-fact')),
        );
        if (rtl) {
          expect(view.right - heading.right, margin);
          expect(view.right - first.right, margin);
          expect(view.right - fact.right, lessThanOrEqualTo(margin + 0.5));
        } else {
          expect(heading.left - view.left, margin);
          expect(first.left - view.left, margin);
          expect(fact.left - view.left, margin);
        }
        await _finish(tester, home);
      });
    }
  }

  testWidgets('every numeral is a button at least 48 dp tall and wide', (
    tester,
  ) async {
    final home = await _open(
      tester,
      size: const Size(320, 3600),
      seed: _everything,
    );
    await _reveal(tester, find.text(_heading));

    final buttons = find.descendant(
      of: _card(),
      matching: find.byType(InkWell),
    );
    expect(buttons, findsNWidgets(3));
    for (final button in buttons.evaluate()) {
      final box = button.renderObject! as RenderBox;
      expect(box.size.height, greaterThanOrEqualTo(48));
      expect(box.size.width, greaterThanOrEqualTo(48));
    }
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
      final home = await _open(
        tester,
        size: const Size(320, 640),
        trueBlack: black,
        seed: (home) {
          _hold(home, 'Music', [_artist(home.ids['Music']!, 1, 'Band', 4)]);
          _hold(home, 'Films', [
            for (var i = 1; i <= 12040; i++)
              _movie(home.ids['Films']!, i, 'Film $i', year: 1927),
          ]);
          _hold(home, 'Shows', [
            _series(
              home.ids['Shows']!,
              1,
              'A Very Long Series Title That Must Wrap Over Several Lines',
              seasons: 14,
            ),
          ]);
        },
      );
      await _reveal(tester, find.text(_heading));

      double? base;
      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        await _reveal(
          tester,
          find.byKey(const ValueKey('library-numbers-fact')),
        );
        expect(tester.takeException(), isNull);
        final height = _lineHeight(
          tester,
          find.descendant(of: _card(), matching: find.text('Movies')),
        );
        base ??= height;
        expect(
          height,
          greaterThanOrEqualTo(base * scale * 0.9),
          reason: 'the text is not scaled to $scale',
        );
        _expectNothingCut(tester);
        expectTextFits(find.text(_heading));
        expectTextFits(find.byKey(const ValueKey('library-numbers-watch')));
        expectTextFits(find.byKey(const ValueKey('library-numbers-size')));
        expectTextFits(find.byKey(const ValueKey('library-numbers-fact')));
        expectTextFits(
          find.descendant(of: _card(), matching: find.text('Movies')),
        );
        expectTextFits(
          find.descendant(of: _card(), matching: find.text('12,040')),
        );
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      semantics.dispose();
      await _finish(tester, home);
    });
  }

  testWidgets('each numeral has its own state colour, icon and word', (
    tester,
  ) async {
    final home = await _open(
      tester,
      names: const ['Films', 'Shows', 'Music', 'Books'],
      seed: (home) {
        _everything(home);
        _hold(home, 'Books', [
          Author(
            ref: ItemRef(
              instanceId: home.ids['Books']!,
              kind: MediaKind.author,
              remoteId: 1,
            ),
            title: 'Writer',
            sortTitle: 'Writer',
            monitored: true,
            state: ItemState.downloaded,
            totalBookCount: 5,
            sizeOnDisk: 1,
          ),
        ]);
      },
    );
    await _reveal(tester, find.text(_heading));

    final expected = {
      NumberKind.movies: (
        ItemState.downloading,
        Icons.movie_outlined,
        'Movies',
        'Films',
      ),
      NumberKind.shows: (ItemState.unreleased, Icons.tv, 'Shows', 'Shows'),
      NumberKind.albums: (
        ItemState.partial,
        Icons.album_outlined,
        'Albums',
        'Music',
      ),
      NumberKind.books: (
        ItemState.downloaded,
        Icons.menu_book_outlined,
        'Books',
        'Books',
      ),
    };
    for (final MapEntry(key: kind, value: (tone, icon, label, service))
        in expected.entries) {
      final tile = tester.widget<StatTile>(
        find.descendant(
          of: find.byKey(ValueKey(('number', kind))),
          matching: find.byType(StatTile),
        ),
      );
      expect(tile.tone, tone, reason: label);
      expect(tile.icon, icon, reason: label);
      expect(tile.label, label);
      expect(tile.hint, 'Opens the statistics of $service', reason: label);
    }
    await _finish(tester, home);
  });

  testWidgets('a tile speaks which statistics it opens', (tester) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(tester, seed: _everything);
    await _reveal(tester, find.text(_heading));

    final node = tester.getSemantics(
      find.descendant(
        of: find.byKey(const ValueKey(('number', NumberKind.movies))),
        matching: find.byType(StatTile),
      ),
    );
    expect(node.hint, 'Opens the statistics of Films');
    semantics.dispose();
    await _finish(tester, home);
  });

  testWidgets('the card sits 32 dp below what is above it', (tester) async {
    final home = await _open(tester, seed: _everything);
    await _reveal(tester, find.text(_heading));

    expect(
      tester.getTopLeft(find.text(_heading)).dy - tester.getTopLeft(_card()).dy,
      32,
    );
    final padding = tester.widget<Padding>(_card());
    expect(padding.padding, const EdgeInsets.only(top: 32));
    await _finish(tester, home);
  });

  for (final width in [360.0, 600.0, 1000.0, 1200.0]) {
    final margin = width < 600
        ? 16.0
        : width <= 840 + 48
        ? 24.0
        : (width - 840) / 2;
    for (final rtl in [false, true]) {
      testWidgets('the lines under the numerals keep the page margin on both '
          'sides, ${width.round()} dp ${rtl ? 'right to left' : 'left to '
                    'right'}', (tester) async {
        final home = await _open(
          tester,
          size: Size(width, 3600),
          rtl: rtl,
          seed: _everything,
        );
        await _reveal(tester, find.text(_heading));

        final padding = tester
            .widget<Padding>(
              find
                  .ancestor(
                    of: find.byKey(const ValueKey('library-numbers-fact')),
                    matching: find.byType(Padding),
                  )
                  .first,
            )
            .padding
            .resolve(rtl ? TextDirection.rtl : TextDirection.ltr);
        expect(padding.left, margin);
        expect(padding.right, margin);
        expect(padding.top, 12);
        expect(padding.bottom, 0);
        await _finish(tester, home);
      });
    }
  }
}

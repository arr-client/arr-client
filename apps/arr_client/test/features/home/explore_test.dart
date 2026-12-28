library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/features/home/explore_chips.dart';
import 'package:arr_client/features/home/explore_page.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../text_fits.dart';
import '../activity/queue/support.dart' show go, step;
import 'services_strip_test.dart' show noon;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.library,
};

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

class _Saved extends FakeLibrary {
  _Saved() : super(items: <LibraryItem>[]);

  var saved = 0;

  ServiceFailure? savedFailure;

  @override
  ServiceResult<Cached<List<LibraryItem>>?> cachedList() async {
    saved++;
    await gate?.future;
    final failure = savedFailure;
    if (failure != null) return Err(failure);
    return super.cachedList();
  }
}

final _early = DateTime.utc(2026, 11, 20, 9, 30);
final _late = DateTime.utc(2026, 11, 26, 11, 15);

List<MediaImage> _poster(String name) => [
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

Movie _movie(
  String instance,
  int id,
  String title, {
  int? minutes,
  List<String> genres = const [],
  ItemState state = ItemState.downloaded,
  int? year,
  List<MediaImage> images = const [],
}) => Movie(
  ref: ItemRef(instanceId: instance, kind: MediaKind.movie, remoteId: id),
  title: title,
  sortTitle: title,
  monitored: true,
  state: state,
  year: year,
  images: images,
  runtime: minutes == null ? null : Duration(minutes: minutes),
  genres: genres,
);

Series _series(
  String instance,
  int id,
  String title, {
  int? minutes,
  List<String> genres = const [],
}) => Series(
  ref: ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: id),
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.downloaded,
  runtime: minutes == null ? null : Duration(minutes: minutes),
  genres: genres,
);

List<LibraryItem> _films(String id) => [
  _movie(id, 1, 'Laugh One', minutes: 90, genres: ['Comedy', 'Drama']),
  _movie(id, 2, 'Laugh Two', minutes: 95, genres: ['comedy']),
  _movie(id, 3, 'Laugh Three', minutes: 120, genres: ['Comedy']),
  _movie(
    id,
    4,
    'Laugh Four',
    minutes: 80,
    genres: ['Comedy'],
    state: ItemState.missing,
  ),
  _movie(id, 5, 'Dramatic', genres: ['Drama']),
  _movie(id, 6, 'Drama Two', minutes: 131, genres: ['Drama']),
];

List<LibraryItem> _shows(String id) => [
  _series(id, 1, 'Funny Show', minutes: 45, genres: ['Comedy']),
  _series(id, 2, 'Funny Show Two', minutes: 45, genres: ['COMEDY']),
];

void _save(
  HomeHarness home, {
  List<LibraryItem>? films,
  List<LibraryItem>? shows,
  DateTime? filmsAt,
  DateTime? showsAt,
}) {
  home.server('Films').library.cached = Cached(
    films ?? _films(home.ids['Films']!),
    fetchedAt: filmsAt ?? _late,
  );
  home.server('Shows').library.cached = Cached(
    shows ?? _shows(home.ids['Shows']!),
    fetchedAt: showsAt ?? _late,
  );
}

Future<HomeHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 6000),
  double textScale = 1,
  bool trueBlack = false,
  bool artwork = true,
  ArtworkSpy? spy,
  void Function(HomeHarness home)? seed,
  bool saved = true,
  bool rtl = false,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    size: size,
    offers: _offers,
  );
  if (saved) _save(home);
  seed?.call(home);
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(
    tester,
    textScale: textScale,
    trueBlack: trueBlack,
    rtl: rtl,
    overrides: [?spy?.override],
  );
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

Finder _heading() => find.text('Explore your library');

Finder _chips() => find.byType(ExploreChip);

Finder _chip(String label) =>
    find.widgetWithText(ExploreChip, label, skipOffstage: false);

String _uri(WidgetTester tester) {
  final page = find.byType(ExplorePage);
  if (page.evaluate().isNotEmpty) {
    return GoRouterState.of(tester.element(page)).uri.toString();
  }
  final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
  final router = app.routerConfig! as GoRouter;
  return router.routerDelegate.currentConfiguration.last.matchedLocation;
}

void _visit(WidgetTester tester, String location) {
  final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
  unawaited((app.routerConfig! as GoRouter).push<void>(location));
}

Future<void> _open1(WidgetTester tester, String label) async {
  await tester.tap(_chip(label));
  await tester.pumpAndSettle();
}

Finder _cards() => find.byWidgetPredicate(
  (widget) =>
      widget is PosterCard &&
      switch (widget.key) {
        ValueKey(value: ('explore', _, _)) => true,
        _ => false,
      },
  skipOffstage: false,
);

List<String> _titles(WidgetTester tester) => [
  for (final widget in tester.widgetList<PosterCard>(_cards())) widget.title,
];

Finder _stamp() => find.descendant(
  of: find.byType(HomeExplore),
  matching: find.byType(ReadStamp),
);

Finder _pageStamp() => find.descendant(
  of: find.byType(ExplorePage),
  matching: find.byType(ReadStamp),
);

void _expectChipsFit(WidgetTester tester) {
  for (final element in _chips().evaluate()) {
    final label = find.descendant(
      of: find.byWidget(element.widget),
      matching: find.byType(Text),
    );
    expectTextFits(label);
    _expectNotCut(label);
  }
}

void _expectNotCut(Finder text) {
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

void main() {
  group('the choices on Home sit on the page edge', () {
    for (final width in [360.0, 600.0]) {
      for (final rtl in [false, true]) {
        testWidgets(
          '${width.round()} dp ${rtl ? 'right to left' : 'left to right'}',
          (tester) async {
            final home = await _open(tester, size: Size(width, 6000), rtl: rtl);
            final margin = width < 600 ? 16.0 : 24.0;
            final section = tester.getRect(find.byType(HomeExplore));
            final heading = tester.getRect(_heading());
            final wrap = tester.getRect(
              find
                  .descendant(
                    of: find.byType(HomeExplore),
                    matching: find.byType(Wrap),
                  )
                  .first,
            );
            final chip = tester.getRect(_chips().first);
            if (rtl) {
              expect(section.right - heading.right, margin);
              expect(section.right - chip.right, margin);
            } else {
              expect(heading.left - section.left, margin);
              expect(chip.left - section.left, margin);
            }
            expect(heading.top - section.top, 24);
            final note = tester.getRect(
              find.text('Sorted from the titles saved on this phone.'),
            );
            final stamps = find.byType(ReadStamp);
            final above = stamps.evaluate().isEmpty
                ? note.bottom
                : tester.getRect(stamps).bottom;
            expect(wrap.top - above, 8);
            await _finish(tester, home);
          },
        );
      }
    }
  });

  group('the choices on Home', () {
    testWidgets('come from the saved library, most titles first, with the real '
        'counts, and ask nothing of any server', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        seed: (home) {
          home.server('Films').library.failure = const Unreachable();
          home.server('Shows').library.failure = const Unreachable();
        },
      );

      expect(_heading(), findsOneWidget);
      expect(
        find.text('Sorted from the titles saved on this phone.'),
        findsOneWidget,
      );
      expect(_chips(), findsNWidgets(3));
      expect(_chip('Comedy, 6 titles'), findsOneWidget);
      expect(_chip('Drama, 3 titles'), findsOneWidget);
      expect(_chip('Under 100 min, 3 movies'), findsOneWidget);
      expect(_chip('100 to 130 min, 1 movie'), findsNothing);
      expect(find.textContaining('Over 130'), findsNothing);
      final comedy = tester.getTopLeft(_chip('Comedy, 6 titles'));
      final drama = tester.getTopLeft(_chip('Drama, 3 titles'));
      final short = tester.getTopLeft(_chip('Under 100 min, 3 movies'));
      expect(comedy.dy <= drama.dy, isTrue);
      expect(comedy.dy < drama.dy || comedy.dx < drama.dx, isTrue);
      expect(drama.dy < short.dy || drama.dx < short.dx, isTrue);
      expect(home.server('Films').library.listed, 0);
      expect(home.server('Shows').library.listed, 0);
      expect(find.textContaining('cosy'), findsNothing);
      expect(find.textContaining('Recommended'), findsNothing);
      expect(find.textContaining('watched'), findsNothing);
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('are said aloud as buttons with their count, under a header', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(tester);

      expect(
        tester.getSemantics(_chip('Comedy, 6 titles')),
        isSemantics(
          label: 'Comedy, 6 titles',
          isButton: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(find.text('Explore your library')),
        isSemantics(isHeader: true),
      );
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('every choice is at least 48 dp each way', (tester) async {
      final home = await _open(tester);

      expect(_chips(), findsNWidgets(3));
      for (final element in _chips().evaluate()) {
        final size = tester.getSize(find.byWidget(element.widget));
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
      }
      await _finish(tester, home);
    });

    testWidgets('say when the list was read, the oldest of the services', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seed: (home) => _save(home, filmsAt: _late, showsAt: _early),
      );

      expect(_stamp(), findsOneWidget);
      expect(tester.widget<ReadStamp>(_stamp()).readAt, _early);
      expect(
        find.descendant(
          of: find.byType(HomeExplore),
          matching: find.textContaining('Read at'),
        ),
        findsOneWidget,
      );
      await _finish(tester, home);

      final other = await _open(
        tester,
        seed: (home) => _save(home, filmsAt: _early, showsAt: _late),
      );
      expect(tester.widget<ReadStamp>(_stamp()).readAt, _early);
      await _finish(tester, other);
    });

    testWidgets('draw nothing when the library was never saved', (
      tester,
    ) async {
      final home = await _open(tester, saved: false);

      expect(_heading(), findsNothing);
      expect(_chips(), findsNothing);
      expect(find.byType(HomeExplore), findsOneWidget);
      expect(
        find.text('Sorted from the titles saved on this phone.'),
        findsNothing,
      );
      expect(find.byType(ExploreChip), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('draw nothing for an empty saved library', (tester) async {
      final home = await _open(
        tester,
        seed: (home) => _save(home, films: [], shows: []),
      );

      expect(_heading(), findsNothing);
      expect(_chips(), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('draw nothing when no genre has three titles and no length '
        'has three movies', (tester) async {
      final home = await _open(
        tester,
        seed: (home) {
          final id = home.ids['Films']!;
          _save(
            home,
            films: [
              _movie(id, 1, 'A', minutes: 90, genres: ['Comedy']),
              _movie(id, 2, 'B', minutes: 90, genres: ['Comedy']),
              _movie(id, 3, 'C', minutes: 120, genres: ['Drama']),
              _movie(id, 4, 'D', minutes: 120, genres: ['Drama']),
            ],
            shows: [],
          );
        },
      );

      expect(_heading(), findsNothing);
      expect(_chips(), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('draw nothing for titles with no genre and no length', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seed: (home) {
          final id = home.ids['Films']!;
          _save(
            home,
            films: [for (var i = 1; i <= 6; i++) _movie(id, i, 'Film $i')],
            shows: [],
          );
        },
      );

      expect(_heading(), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('draw nothing while the saved library is being read, then '
        'appear', (tester) async {
      final slow = _Saved()..gate = Completer<void>();
      final home = await _open(
        tester,
        seed: (home) {
          slow.cached = home.server('Films').library.cached;
          home.server('Films').library = slow;
        },
      );

      expect(_heading(), findsNothing);
      expect(_chips(), findsNothing);

      slow.gate!.complete();
      await tester.pumpAndSettle();

      expect(_heading(), findsOneWidget);
      expect(_chip('Comedy, 6 titles'), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('draw nothing when every read failed and nothing is held', (
      tester,
    ) async {
      final broken = _Saved()..savedFailure = const Unreachable();
      final home = await _open(
        tester,
        saved: false,
        seed: (home) {
          home.server('Films').library = broken;
          home.server('Shows').library = _Saved()
            ..savedFailure = const Unreachable();
        },
      );

      expect(_heading(), findsNothing);
      expect(_chips(), findsNothing);
      expect(find.byType(MaterialBanner), findsNothing);
      expect(find.textContaining('could not be read'), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('keep what one service holds when another cannot be read', (
      tester,
    ) async {
      final broken = _Saved()..savedFailure = const Unreachable();
      final home = await _open(
        tester,
        seed: (home) => home.server('Shows').library = broken,
      );

      expect(_chip('Comedy, 4 titles'), findsOneWidget);
      expect(_chip('Drama, 3 titles'), findsOneWidget);
      expect(_chip('Comedy, 6 titles'), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('are read again on a pull to refresh and on coming back', (
      tester,
    ) async {
      final counting = _Saved();
      final home = await _open(
        tester,
        seed: (home) {
          counting.cached = Cached(
            _films(home.ids['Films']!),
            fetchedAt: _late,
          );
          home.server('Films').library = counting;
        },
      );
      expect(_chip('Comedy, 6 titles'), findsOneWidget);
      final before = counting.saved;
      final id = home.ids['Films']!;

      _save(
        home,
        films: [
          ..._films(id),
          _movie(id, 7, 'Laugh Five', minutes: 70, genres: ['Comedy']),
        ],
      );
      counting.cached = home.server('Films').library.cached;
      unawaited(
        tester
            .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
            .show(),
      );
      await tester.pumpAndSettle();

      expect(counting.saved, greaterThan(before));
      expect(_chip('Comedy, 7 titles'), findsOneWidget);
      expect(_chip('Under 100 min, 4 movies'), findsOneWidget);

      final again = counting.saved;
      counting.cached = Cached([
        ..._films(id),
        _movie(id, 8, 'Laugh Six', minutes: 70, genres: ['Comedy']),
        _movie(id, 9, 'Laugh Seven', minutes: 70, genres: ['Comedy']),
      ], fetchedAt: _late);
      await go(tester, 'More');
      home.now = home.now.add(const Duration(minutes: 5));
      await go(tester, 'Home');
      await tester.pumpAndSettle();

      expect(counting.saved, greaterThan(again));
      expect(_chip('Comedy, 8 titles'), findsOneWidget);
      await _finish(tester, home);
    });
  });

  group('the page of a choice', () {
    testWidgets('a genre opens its name at the top and a rail per kind, each '
        'with a heading and count', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(tester);

      await _open1(tester, 'Comedy, 6 titles');

      expect(_uri(tester), '/explore?genre=Comedy');
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Comedy')),
        findsOneWidget,
      );
      expect(find.text('Movies'), findsOneWidget);
      expect(find.text('Series'), findsOneWidget);
      expect(find.text('4 titles'), findsOneWidget);
      expect(find.text('2 titles'), findsOneWidget);
      expect(find.text('Artists'), findsNothing);
      expect(find.text('Albums'), findsNothing);
      expect(find.text('Books'), findsNothing);
      expect(_titles(tester), [
        'Laugh Four',
        'Laugh One',
        'Laugh Three',
        'Laugh Two',
        'Funny Show',
        'Funny Show Two',
      ]);
      expect(find.bySemanticsLabel('Movies, 4 titles'), findsOneWidget);
      expect(find.bySemanticsLabel('Series, 2 titles'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Movies')),
        isSemantics(isHeader: true),
      );
      expect(_pageStamp(), findsOneWidget);
      expect(tester.widget<ReadStamp>(_pageStamp()).readAt, _late);
      expect(home.server('Films').library.listed, 0);
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('a poster says what it is and shows the shared state chip '
        'only where there is one', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(tester);

      await _open1(tester, 'Comedy, 6 titles');

      expect(
        find.bySemanticsLabel(RegExp(r'^Laugh One, Downloaded, ')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Laugh Four, (?!Downloaded)')),
        findsOneWidget,
      );
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('a title is never in a rail twice', (tester) async {
      final home = await _open(
        tester,
        seed: (home) {
          final id = home.ids['Films']!;
          _save(
            home,
            films: [
              ..._films(id),
              _movie(id, 20, 'Laugh One', genres: ['Comedy']),
            ],
          );
        },
      );

      await _open1(tester, 'Comedy, 6 titles');

      expect(_titles(tester).where((t) => t == 'Laugh One'), hasLength(1));
      expect(find.text('4 titles'), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('a length opens movies of that length and no series', (
      tester,
    ) async {
      final home = await _open(tester);

      await _open1(tester, 'Under 100 min, 3 movies');

      expect(_uri(tester), '/explore?length=short');
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Under 100 min'),
        ),
        findsOneWidget,
      );
      expect(_titles(tester), ['Laugh Four', 'Laugh One', 'Laugh Two']);
      expect(find.text('Series'), findsNothing);
      expect(find.text('3 titles'), findsOneWidget);
      expect(
        find.text('Movies only. A title with no length is not listed.'),
        findsOneWidget,
      );
      await _finish(tester, home);
    });

    testWidgets('a poster opens its title', (tester) async {
      final home = await _open(tester);
      await _open1(tester, 'Comedy, 6 titles');

      await tester.tap(
        find.byWidgetPredicate(
          (widget) => widget is PosterCard && widget.title == 'Laugh One',
        ),
      );
      await tester.pumpAndSettle();

      expect(_uri(tester), startsWith('/instances/${home.ids['Films']}/'));
      await _finish(tester, home);
    });

    testWidgets('a name the saved library does not hold says so and shows no '
        'rail', (tester) async {
      final home = await _open(tester);

      _visit(tester, '/explore?genre=Horror');
      await tester.pumpAndSettle();

      expect(
        find.text('Nothing in the saved library is under this name now.'),
        findsOneWidget,
      );
      expect(find.byType(PosterRail), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('a genre matches whatever the case of the link', (
      tester,
    ) async {
      final home = await _open(tester);

      _visit(tester, '/explore?genre=comedy');
      await tester.pumpAndSettle();

      expect(_titles(tester), hasLength(6));
      await _finish(tester, home);
    });

    testWidgets('a pull to refresh reads the saved list again', (tester) async {
      final counting = _Saved();
      final home = await _open(
        tester,
        seed: (home) {
          counting.cached = Cached(
            _films(home.ids['Films']!),
            fetchedAt: _late,
          );
          home.server('Films').library = counting;
        },
      );
      await _open1(tester, 'Comedy, 6 titles');
      final before = counting.saved;
      final id = home.ids['Films']!;
      counting.cached = Cached([
        ..._films(id),
        _movie(id, 7, 'Laugh Five', genres: ['Comedy']),
      ], fetchedAt: _late);

      unawaited(
        tester
            .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
            .show(),
      );
      await tester.pumpAndSettle();

      expect(counting.saved, greaterThan(before));
      expect(_titles(tester), contains('Laugh Five'));
      expect(find.text('5 titles'), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('while the saved list is read shows progress, then the rails', (
      tester,
    ) async {
      final slow = _Saved()..gate = Completer<void>();
      final home = await _open(
        tester,
        saved: false,
        seed: (home) {
          slow.cached = Cached(_films(home.ids['Films']!), fetchedAt: _late);
          home.server('Films').library = slow;
        },
      );
      _visit(tester, '/explore?genre=Comedy');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        find.text('Nothing in the saved library is under this name now.'),
        findsNothing,
      );

      slow.gate!.complete();
      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(_titles(tester), hasLength(4));
      await _finish(tester, home);
    });

    testWidgets('when it cannot be read is a quiet line with a 48 dp Retry '
        'that reads again', (tester) async {
      final broken = _Saved()..savedFailure = const Unreachable();
      final other = _Saved()..savedFailure = const Unreachable();
      final home = await _open(
        tester,
        saved: false,
        seed: (home) {
          broken.cached = Cached(_films(home.ids['Films']!), fetchedAt: _late);
          home.server('Films').library = broken;
          home.server('Shows').library = other;
        },
      );
      _visit(tester, '/explore?genre=Comedy');
      await tester.pumpAndSettle();

      expect(
        find.textContaining('The saved library could not be read'),
        findsOneWidget,
      );
      expect(find.byType(MaterialBanner), findsNothing);
      expect(find.byType(PosterRail), findsNothing);
      final retry = find.widgetWithText(TextButton, 'Retry');
      expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(retry).width, greaterThanOrEqualTo(48));
      final before = broken.saved;

      broken.savedFailure = null;
      other.savedFailure = null;
      await tester.tap(retry);
      await tester.pumpAndSettle();

      expect(broken.saved, greaterThan(before));
      expect(
        find.textContaining('The saved library could not be read'),
        findsNothing,
      );
      expect(_titles(tester), hasLength(4));
      await _finish(tester, home);
    });

    testWidgets('keeps the rails and says so when one service fails after '
        'being read', (tester) async {
      final flaky = _Saved();
      final home = await _open(
        tester,
        seed: (home) {
          flaky.cached = home.server('Shows').library.cached;
          home.server('Shows').library = flaky;
        },
      );
      await _open1(tester, 'Comedy, 6 titles');
      expect(_titles(tester), hasLength(6));

      flaky.savedFailure = const Unreachable();
      unawaited(
        tester
            .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
            .show(),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('The saved library could not be read'),
        findsOneWidget,
      );
      expect(_titles(tester), hasLength(6));
      expect(_pageStamp(), findsOneWidget);
      await _finish(tester, home);
    });
  });

  group('artwork', () {
    testWidgets('off asks for no picture and makes no request', (tester) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        artwork: false,
        spy: spy,
        seed: (home) {
          final id = home.ids['Films']!;
          _save(
            home,
            films: [
              for (var i = 1; i <= 4; i++)
                _movie(
                  id,
                  i,
                  'Film $i',
                  genres: ['Comedy'],
                  images: _poster('p$i'),
                ),
            ],
            shows: [],
          );
        },
      );
      await _open1(tester, 'Comedy, 4 titles');

      expect(_cards(), findsNWidgets(4));
      expect(find.byType(Image, skipOffstage: false), findsNothing);
      expect(
        find.byWidgetPredicate((widget) {
          if (widget is! Image) return false;
          var provider = widget.image;
          while (provider is ResizeImage) {
            provider = provider.imageProvider;
          }
          return provider is! AssetImage;
        }, skipOffstage: false),
        findsNothing,
      );
      expect(spy.served, isEmpty);
      expect(counter.clients, 0);
      await _finish(tester, home);
    });

    testWidgets('on shows the posters', (tester) async {
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        spy: spy,
        seed: (home) {
          final id = home.ids['Films']!;
          _save(
            home,
            films: [
              for (var i = 1; i <= 4; i++)
                _movie(
                  id,
                  i,
                  'Film $i',
                  genres: ['Comedy'],
                  images: _poster('p$i'),
                ),
            ],
            shows: [],
          );
        },
      );
      await _open1(tester, 'Comedy, 4 titles');

      expect(spy.served, isNotEmpty);
      expect(
        find.descendant(
          of: find.byType(ExplorePage),
          matching: find.byType(Image),
        ),
        findsNWidgets(4),
      );
      await _finish(tester, home);
    });
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('Home choices and the page fit 320 dp from 100% to 300% text, '
        'accessible, $name', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        size: const Size(320, 9000),
        trueBlack: black,
        seed: (home) {
          final id = home.ids['Films']!;
          _save(
            home,
            films: [
              for (var i = 1; i <= 5; i++)
                _movie(
                  id,
                  i,
                  'A Very Long Film Title That Must Wrap Over Many Lines $i',
                  minutes: 80,
                  genres: ['A Genre With A Really Long Name That Must Wrap'],
                  year: 2001,
                ),
            ],
            shows: [],
            filmsAt: DateTime.utc(2026, 11, 20, 8),
          );
        },
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        await home.pump(tester, textScale: scale, trueBlack: black);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expectTextFits(find.text('Explore your library'));
        _expectNotCut(find.text('Explore your library'));
        expectTextFits(find.textContaining('Sorted from'));
        _expectNotCut(find.textContaining('Sorted from'));
        expectTextFits(
          find.descendant(
            of: find.byType(HomeExplore),
            matching: find.textContaining('Read at'),
          ),
        );
        _expectChipsFit(tester);
        expect(_chips(), findsNWidgets(2));
        for (final element in _chips().evaluate()) {
          final size = tester.getSize(find.byWidget(element.widget));
          expect(size.height, greaterThanOrEqualTo(48));
          expect(size.width, lessThanOrEqualTo(320));
        }
        expect(tester.getRect(_chips().first).right, lessThanOrEqualTo(320));

        await tester.tap(_chips().first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expectTextFits(
          find.descendant(of: find.byType(AppBar), matching: find.byType(Text)),
        );
        expectTextFits(find.text('Movies'));
        expectTextFits(find.text('5 titles'));
        expectTextFits(
          find.textContaining('A Very Long Film Title', skipOffstage: false),
        );
        expect(tester.takeException(), isNull);
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      semantics.dispose();
      await _finish(tester, home);
    });
  }

  testWidgets('the page opens from a service without a library list', (
    tester,
  ) async {
    final home = await _open(tester, saved: false);

    _visit(tester, '/explore');
    await tester.pumpAndSettle();

    expect(find.byType(ExplorePage), findsOneWidget);
    expect(find.byType(PosterRail), findsNothing);
    await _finish(tester, home);
    await step(tester);
  });
}

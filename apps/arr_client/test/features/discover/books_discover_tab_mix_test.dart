library;

import 'dart:ui' show Tristate;

import 'package:arr_client/app/navigation/destinations.dart';
import 'package:arr_client/features/discover/discover_browse.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ui/testing/accessibility.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart';
import '../../text_fits.dart';
import 'book_discover_support.dart';
import 'books_discover_tab_test.dart' show booksLibrary;
import 'music_support.dart';
import 'support.dart' show FakeSonarrLookup;
import 'tab_support.dart';

class BooksModule extends FakeModule {
  BooksModule({this.withShelf = true})
    : super(
        'readarr',
        offers: const {CapabilityKind.library, CapabilityKind.lookup},
        category: ModuleCategory.books,
        itemKind: MediaKind.author,
      );

  final bool withShelf;

  final libraries = <String, LibraryProvider>{};

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final library = libraries.putIfAbsent(
      context.instance.name,
      () => withShelf
          ? booksLibrary(context.instance.id)
          : FakeLibrary(itemKind: MediaKind.author),
    );
    final Capability? found = switch (T) {
      const (LibraryProvider) => library,
      _ => null,
    };
    return found as T?;
  }
}

class _ImportLists extends FakeSonarrLookup implements ImportListMovies {
  _ImportLists() {
    kinds = const {MediaKind.movie};
  }

  @override
  ServiceResult<ImportListMovieShelf> importListMovies() async =>
      const Ok(ImportListMovieShelf(movies: [], inLibrary: 0));
}

class _FilmsModule extends FakeModule {
  _FilmsModule()
    : super(
        'radarr',
        offers: const {CapabilityKind.library, CapabilityKind.lookup},
        category: ModuleCategory.movies,
        itemKind: MediaKind.movie,
      );

  final lookup = _ImportLists();
  final films = FakeLibrary(itemKind: MediaKind.movie);

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (LookupProvider) => lookup,
      const (LibraryProvider) => films,
      _ => null,
    };
    return found as T?;
  }
}

class _MusicModule extends FakeModule {
  _MusicModule()
    : super(
        'lidarr',
        offers: const {CapabilityKind.library, CapabilityKind.lookup},
        category: ModuleCategory.music,
        itemKind: MediaKind.artist,
      );

  final libraries = <String, MusicDiscoverLibrary>{};

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final library = libraries.putIfAbsent(
      context.instance.name,
      MusicDiscoverLibrary.new,
    );
    final Capability? found = switch (T) {
      const (LibraryProvider) => library,
      _ => null,
    };
    return found as T?;
  }
}

void _seedSeerr(TabSeerr seerr) {
  seerr.pages[DiscoveryCategory.trending] = tabPage([
    entry(1, 'Dune Night', poster: 'dune'),
  ]);
}

Navigation _navigation(TabHarness home) =>
    Navigation.of(home.app.services.registry.scope);

Future<TabHarness> _withoutSeerr(
  WidgetTester tester,
  List<FakeModule> modules,
  List<(FakeModule, String)> instances, {
  Size size = const Size(400, 3200),
  bool trueBlack = false,
}) async {
  final home = await TabHarness.start(
    tester,
    permissions: const {},
    size: size,
    extra: modules,
  );
  await home.app.services.profiles.deleteInstance(home.instanceId);
  for (final (module, name) in instances) {
    await home.app.add(module, name);
  }
  await home.pump(tester, trueBlack: trueBlack);
  return home;
}

bool _isSelected(WidgetTester tester, String label) =>
    tester
        .getSemantics(find.text(label))
        .getSemanticsData()
        .flagsCollection
        .isSelected ==
    Tristate.isTrue;

Finder get _scrollable => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

void _expectChoice(WidgetTester tester, String selected, double width) {
  for (final label in ['Movies', 'Music', 'Books']) {
    final chip = find.ancestor(
      of: find.descendant(of: _segmented, matching: find.text(label)),
      matching: find.byType(ChoiceChip),
    );
    final rect = tester.getRect(chip);
    expect(rect.left, greaterThanOrEqualTo(0), reason: label);
    expect(rect.right, lessThanOrEqualTo(width), reason: label);
    expect(rect.height, greaterThanOrEqualTo(48), reason: label);
    expectTextFits(find.descendant(of: _segmented, matching: find.text(label)));
    expect(_isSelected(tester, label), label == selected, reason: label);
  }
  expect(tester.takeException(), isNull);
}

Finder get _segmented => find.byWidgetPredicate(
  (widget) =>
      widget is ChoiceChip &&
      widget.label is Text &&
      const {'Movies', 'Music', 'Books'}.contains((widget.label as Text).data),
);

Finder _segment(String label) =>
    find.descendant(of: _segmented, matching: find.text(label));

void main() {
  testWidgets('with Seerr and Readarr the tab is the Seerr rails and not the '
      'books rails', (tester) async {
    final books = BooksModule();
    final home = await TabHarness.start(
      tester,
      permissions: TabHarness.browsing,
      seed: _seedSeerr,
      extra: [books],
    );
    await home.app.add(books, 'Alpha');
    await home.pump(tester);

    expect(find.byType(DiscoverBrowse), findsOneWidget);
    expect(find.text('Trending'), findsWidgets);
    expect(find.text('Dune Night'), findsWidgets);
    expect(find.text('Next in your series'), findsNothing);
    expect(find.text('Search for a book or an author'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('with two Readarr services the tab shows the first in the '
      'order of the profile', (tester) async {
    final books = BooksModule();
    final home = await _withoutSeerr(
      tester,
      [books],
      [(books, 'Alpha'), (books, 'Beta')],
    );
    final alpha = books.libraries['Alpha']! as BookShelfLibrary;
    final beta = books.libraries['Beta']! as BookShelfLibrary;

    expect(alpha.listed, greaterThan(0));
    expect(beta.listed, 0);
    expect(find.text('Next in your series'), findsOneWidget);
    expect(_segmented, findsNothing);
    await home.stop(tester);
  });

  testWidgets('Readarr alone offers Browse and never Requests or Issues', (
    tester,
  ) async {
    final books = BooksModule();
    final home = await _withoutSeerr(tester, [books], [(books, 'Alpha')]);

    expect(_navigation(home).discoverTabs, [DiscoverTab.browse]);
    expect(_navigation(home).destinations, contains(AppDestination.discover));
    await home.stop(tester);
  });

  testWidgets('a books service that offers no shelf does not offer the tab', (
    tester,
  ) async {
    final books = BooksModule(withShelf: false);
    final home = await _withoutSeerr(tester, [books], [(books, 'Alpha')]);

    expect(_navigation(home).discoverTabs, isEmpty);
    expect(
      _navigation(home).destinations,
      isNot(contains(AppDestination.discover)),
    );
    await home.stop(tester);
  });

  testWidgets('Seerr without request permissions and Readarr offers Browse '
      'only', (tester) async {
    final books = BooksModule();
    final home = await TabHarness.start(
      tester,
      permissions: const {},
      extra: [books],
    );
    await home.app.add(books, 'Alpha');
    await home.pump(tester);

    expect(_navigation(home).discoverTabs, [DiscoverTab.browse]);
    await home.stop(tester);
  });

  testWidgets('Seerr with request and issue permissions, and Readarr, '
      'offers Browse, Requests and Issues', (tester) async {
    final books = BooksModule();
    final home = await TabHarness.start(
      tester,
      permissions: const {
        ServicePermission.requestMovies,
        ServicePermission.viewIssues,
      },
      extra: [books],
    );
    await home.app.add(books, 'Alpha');
    await home.pump(tester);

    expect(_navigation(home).discoverTabs, [
      DiscoverTab.browse,
      DiscoverTab.requests,
      DiscoverTab.issues,
    ]);
    await home.stop(tester);
  });

  testWidgets('Lidarr and Readarr with no Seerr open on Music and reach '
      'Books from a choice', (tester) async {
    final music = _MusicModule();
    final books = BooksModule();
    final home = await _withoutSeerr(
      tester,
      [music, books],
      [(music, 'Songs'), (books, 'Reads')],
    );
    music.libraries['Songs']!.items = [
      singer('songs', 1, 'Air', genres: ['Electronic']),
    ];

    expect(_navigation(home).discoverTabs, [DiscoverTab.browse]);
    expect(_segmented, findsNWidgets(2));
    expect(find.text('Search for an artist to add'), findsOneWidget);
    expect(find.text('Next in your series'), findsNothing);

    await tester.tap(_segment('Books'));
    await tester.pumpAndSettle();

    expect(find.text('Next in your series'), findsOneWidget);
    expect(find.text('Search for an artist to add'), findsNothing);

    await tester.tap(_segment('Music'));
    await tester.pumpAndSettle();

    expect(find.text('Search for an artist to add'), findsOneWidget);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 11));
    await home.stop(tester);
  });

  testWidgets('Lidarr and Readarr with Seerr stay the Seerr rails with no '
      'choice', (tester) async {
    final music = _MusicModule();
    final books = BooksModule();
    final home = await TabHarness.start(
      tester,
      permissions: TabHarness.browsing,
      seed: _seedSeerr,
      extra: [music, books],
    );
    await home.app.add(music, 'Songs');
    await home.app.add(books, 'Reads');
    await home.pump(tester);

    expect(find.text('Dune Night'), findsWidgets);
    expect(_segmented, findsNothing);
    expect(find.text('Next in your series'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('Radarr, Lidarr and Readarr with no Seerr give a Movies, Music '
      'and Books choice that opens on Movies', (tester) async {
    final films = _FilmsModule();
    final music = _MusicModule();
    final books = BooksModule();
    final home = await _withoutSeerr(
      tester,
      [films, music, books],
      [(films, 'Films'), (music, 'Songs'), (books, 'Reads')],
    );

    expect(_navigation(home).discoverTabs, [DiscoverTab.browse]);
    expect(_segmented, findsNWidgets(3));
    expect(find.text('From your import lists'), findsOneWidget);
    _expectChoice(tester, 'Movies', 400);

    await tester.tap(_segment('Books'));
    await tester.pumpAndSettle();
    expect(find.text('Next in your series'), findsOneWidget);
    expect(find.text('From your import lists'), findsNothing);
    _expectChoice(tester, 'Books', 400);

    await tester.tap(_segment('Music'));
    await tester.pumpAndSettle();
    expect(find.text('Search for an artist to add'), findsOneWidget);
    _expectChoice(tester, 'Music', 400);
    await _settle(tester);
    await home.stop(tester);
  });

  testWidgets('the choice of three starts again on Movies when the profile '
      'changes', (tester) async {
    final films = _FilmsModule();
    final music = _MusicModule();
    final books = BooksModule();
    final home = await _withoutSeerr(
      tester,
      [films, music, books],
      [(films, 'Films'), (music, 'Songs'), (books, 'Reads')],
    );
    await tester.tap(_segment('Books'));
    await tester.pumpAndSettle();
    expect(_isSelected(tester, 'Books'), isTrue);
    expect(find.text('Next in your series'), findsOneWidget);

    final lidarr = home.app.services.registry.scope!
        .providers(CapabilityKind.library)
        .map((entry) => entry.$1)
        .firstWhere(
          (active) => active.module.descriptor.category == ModuleCategory.music,
        );
    await home.app.services.profiles.deleteInstance(lidarr.instance.id);
    await tester.pumpAndSettle();

    expect(_segmented, findsNWidgets(2));
    expect(_isSelected(tester, 'Movies'), isTrue);
    expect(_isSelected(tester, 'Books'), isFalse);
    expect(find.text('From your import lists'), findsOneWidget);
    expect(find.text('Next in your series'), findsNothing);
    await _settle(tester);
    await home.stop(tester);
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('the Movies, Music and Books choice fits 320 x 640 from 100% '
        'to 300% text, wraps and is accessible in all three views, $name', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      final films = _FilmsModule();
      final music = _MusicModule();
      final books = BooksModule();
      final home = await _withoutSeerr(
        tester,
        [films, music, books],
        [(films, 'Films'), (music, 'Songs'), (books, 'Reads')],
        size: const Size(320, 640),
        trueBlack: black,
      );

      for (final view in ['Movies', 'Music', 'Books']) {
        await tester.tap(_segment(view));
        await tester.pumpAndSettle();
        for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          await home.pump(tester, textScale: scale, trueBlack: black);
          _expectChoice(tester, view, 320);
          expectTextFits(
            find.descendant(
              of: find.byType(ChoiceChip),
              matching: find.byType(Text),
            ),
          );
        }
        final tops = {
          for (final label in ['Movies', 'Music', 'Books'])
            tester
                .getRect(
                  find.ancestor(
                    of: find.descendant(
                      of: _segmented,
                      matching: find.text(label),
                    ),
                    matching: find.byType(ChoiceChip),
                  ),
                )
                .top,
        };
        expect(tops.length, greaterThan(1), reason: 'wraps at 300% in $view');
        await expectAccessibleThroughout(
          tester,
          scrollable: _scrollable,
          bothThemes: false,
        );
        tester.platformDispatcher.textScaleFactorTestValue = 1;
        await tester.pump();
      }
      semantics.dispose();
      await _settle(tester);
      await home.stop(tester);
    });
  }
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
}

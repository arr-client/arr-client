library;

import 'package:arr_client/app/navigation/destinations.dart';
import 'package:arr_client/features/discover/discover_browse.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart';
import 'book_discover_support.dart';
import 'books_discover_tab_test.dart' show booksLibrary;
import 'music_support.dart';
import 'tab_support.dart';

class _BooksModule extends FakeModule {
  _BooksModule({this.withShelf = true})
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
  List<(FakeModule, String)> instances,
) async {
  final home = await TabHarness.start(
    tester,
    permissions: const {},
    extra: modules,
  );
  await home.app.services.profiles.deleteInstance(home.instanceId);
  for (final (module, name) in instances) {
    await home.app.add(module, name);
  }
  await home.pump(tester);
  return home;
}

Finder get _segmented =>
    find.byWidgetPredicate((widget) => widget is SegmentedButton);

Finder _segment(String label) =>
    find.descendant(of: _segmented, matching: find.text(label));

void main() {
  testWidgets('with Seerr and Readarr the tab is the Seerr rails and not the '
      'books rails', (tester) async {
    final books = _BooksModule();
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
    final books = _BooksModule();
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
    final books = _BooksModule();
    final home = await _withoutSeerr(tester, [books], [(books, 'Alpha')]);

    expect(_navigation(home).discoverTabs, [DiscoverTab.browse]);
    expect(_navigation(home).destinations, contains(AppDestination.discover));
    await home.stop(tester);
  });

  testWidgets('a books service that offers no shelf does not offer the tab', (
    tester,
  ) async {
    final books = _BooksModule(withShelf: false);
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
    final books = _BooksModule();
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
    final books = _BooksModule();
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
    final books = _BooksModule();
    final home = await _withoutSeerr(
      tester,
      [music, books],
      [(music, 'Songs'), (books, 'Reads')],
    );
    music.libraries['Songs']!.items = [
      singer('songs', 1, 'Air', genres: ['Electronic']),
    ];

    expect(_navigation(home).discoverTabs, [DiscoverTab.browse]);
    expect(_segmented, findsOneWidget);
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
    final books = _BooksModule();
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
}

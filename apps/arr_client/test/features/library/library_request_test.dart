library;

import 'package:arr_client/features/library/library_active_filters.dart';
import 'package:arr_client/features/library/library_request.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/navigation_test.dart' show open, usePhone;
import '../../app/support.dart';
import 'library_screen_test.dart'
    show addServer, movie, openLibrary, shown, start;
import 'ordering_support.dart';

const _titles = ['Alpha', 'Beta', 'Delta', 'Gamma'];

ScriptedOrdering _shows() => ScriptedOrdering(
  items: [
    movie('Alpha', year: 2000),
    movie('Beta', year: 2001),
    movie('Delta', year: 2002),
    movie('Gamma', year: 2003),
  ],
  facets: {
    facetGenre: {
      'Alpha': {'Drama'},
      'Beta': {'Drama'},
      'Gamma': {'Comedy'},
    },
  },
);

Future<LibraryView> _saved(TestApp app) async {
  final home = await app.activeProfile;
  return app.services.preferences.view(home, MediaKind.movie);
}

void _request(WidgetTester tester, String instanceId, LibraryFilters filters) {
  ProviderScope.containerOf(tester.element(find.byType(MaterialApp)))
      .read(libraryRequestProvider.notifier)
      .open(kind: MediaKind.movie, instanceId: instanceId, filters: filters);
}

Finder _remove(String filter) => find.descendant(
  of: find.widgetWithText(InputChip, filter),
  matching: find.byIcon(Icons.clear),
);

void main() {
  const drama = LibraryFilters(
    facets: {
      facetGenre: {'Drama'},
    },
  );

  testWidgets('a request narrows the library and shows the filter as a chip', (
    tester,
  ) async {
    final app = await start(tester);
    final id = await addServer(app, 'Shows', _shows());
    await openLibrary(tester, app);
    expect(shown(tester, _titles), _titles);

    _request(tester, id, drama);
    await tester.pumpAndSettle();

    expect(shown(tester, _titles), ['Alpha', 'Beta']);
    expect(find.byType(ActiveFilterRow), findsOneWidget);
    expect(find.widgetWithText(InputChip, 'Genre: Drama'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('the saved view is not written over by a request', (
    tester,
  ) async {
    final app = await start(tester);
    final id = await addServer(app, 'Shows', _shows());
    final home = await app.activeProfile;
    await app.services.preferences.saveView(
      home,
      MediaKind.movie,
      const LibraryView(filters: LibraryFilters(monitored: true)),
    );
    await openLibrary(tester, app);

    _request(tester, id, drama);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, 'Genre: Drama'), findsOneWidget);
    expect((await _saved(app)).filters, const LibraryFilters(monitored: true));

    await app.stop(tester);
  });

  testWidgets('filters chosen after a request are saved as usual', (
    tester,
  ) async {
    final app = await start(tester);
    final id = await addServer(app, 'Shows', _shows());
    final home = await app.activeProfile;
    await app.services.preferences.saveView(
      home,
      MediaKind.movie,
      const LibraryView(filters: LibraryFilters(monitored: true)),
    );
    await openLibrary(tester, app);

    _request(tester, id, drama);
    await tester.pumpAndSettle();
    await tester.ensureVisible(_remove('Genre: Drama'));
    await tester.tap(_remove('Genre: Drama'));
    await tester.pumpAndSettle();
    expect((await _saved(app)).filters, const LibraryFilters());

    final chip = find.widgetWithText(ChoiceChip, 'Unmonitored');
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect((await _saved(app)).filters.monitored, isFalse);
    await app.stop(tester);
  });

  testWidgets('a sort chosen after a request is saved without its filter', (
    tester,
  ) async {
    final app = await start(tester);
    final id = await addServer(app, 'Shows', _shows());
    final home = await app.activeProfile;
    await app.services.preferences.saveView(
      home,
      MediaKind.movie,
      const LibraryView(filters: LibraryFilters(monitored: true)),
    );
    await openLibrary(tester, app);

    _request(tester, id, drama);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sort'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(CheckedPopupMenuItem<LibrarySort>, 'Date added'),
    );
    await tester.pumpAndSettle();

    final saved = await _saved(app);
    expect(saved.sort.field, 'added');
    expect(saved.filters, const LibraryFilters(monitored: true));
    expect(find.widgetWithText(InputChip, 'Genre: Drama'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('a request is applied once', (tester) async {
    final app = await start(tester);
    final id = await addServer(app, 'Shows', _shows());
    await openLibrary(tester, app);

    _request(tester, id, drama);
    await tester.pumpAndSettle();
    await tester.ensureVisible(_remove('Genre: Drama'));
    await tester.tap(_remove('Genre: Drama'));
    await tester.pumpAndSettle();

    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ActiveFilterRow), findsNothing);
    expect(
      ProviderScope.containerOf(tester.element(find.byType(MaterialApp)))
          .read(libraryRequestProvider)!
          .consumed,
      isTrue,
    );
    await app.stop(tester);
  });

  testWidgets('the tab of a request is used once, then the last tab stays', (
    tester,
  ) async {
    usePhone(tester, const Size(400, 800));
    final app = await TestApp.start(tester, modules: [movies, series]);
    await app.add(movies, 'Films');
    final shows = await app.add(series, 'Shows');
    await app.pump(tester);
    await open(tester, 'Library');
    int tab() =>
        DefaultTabController.of(tester.element(find.byType(TabBar))).index;
    expect(tab(), 0);

    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)))
        .read(libraryRequestProvider.notifier)
        .open(kind: MediaKind.series, instanceId: shows);
    await tester.pumpAndSettle();
    final seriesTab = find.descendant(
      of: find.byType(TabBar),
      matching: find.text('Series'),
    );
    final movie = find.descendant(
      of: find.byType(TabBar),
      matching: find.text('Movies'),
    );
    expect(tab(), 1);

    await tester.tap(movie);
    await tester.pumpAndSettle();
    await open(tester, 'More');
    await open(tester, 'Library');
    expect(tab(), 0);
    expect(seriesTab, findsOneWidget);
    await app.stop(tester);
  });
}

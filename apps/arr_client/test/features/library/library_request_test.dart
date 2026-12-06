library;

import 'package:arr_client/features/library/library_active_filters.dart';
import 'package:arr_client/features/library/library_request.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

    await tester.ensureVisible(_remove('Genre: Drama'));
    await tester.tap(_remove('Genre: Drama'));
    await tester.pumpAndSettle();
    expect(find.byType(ActiveFilterRow), findsNothing);
    expect(shown(tester, _titles), _titles);
    expect((await _saved(app)).filters, const LibraryFilters(monitored: true));
    await app.stop(tester);
  });

  testWidgets('a sort chosen after a request is saved without its filter', (
    tester,
  ) async {
    final app = await start(tester);
    final id = await addServer(app, 'Shows', _shows());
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
    expect(saved.filters, const LibraryFilters());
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
}

library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/support.dart';
import 'library_screen_test.dart'
    show addServer, closeSheet, movie, openFilters, openLibrary, shown, start;
import 'ordering_support.dart';

const _titles = ['Alpha', 'Beta', 'Delta', 'Gamma'];

ScriptedOrdering _server(Map<String, int> profiles, Map<int, String> names) =>
    ScriptedOrdering(
      items: [for (final title in profiles.keys) movie(title)],
      facetNames: const [facetMetadataProfile],
      facets: {
        facetMetadataProfile: {
          for (final MapEntry(:key, :value) in profiles.entries)
            key: {'$value'},
        },
      },
      serverOptions: [
        for (final MapEntry(:key, :value) in names.entries)
          ServerOption(
            kind: ServerOptionKind.metadataProfile,
            id: key,
            label: value,
          ),
      ],
    );

Future<(String, String)> _servers(TestApp app) async => (
  await addServer(
    app,
    'Home',
    _server({'Alpha': 1, 'Beta': 2}, {1: 'Standard', 2: 'Deep'}),
  ),
  await addServer(
    app,
    'Cabin',
    _server({'Delta': 1, 'Gamma': 2}, {1: 'Live', 2: 'Deep'}),
  ),
);

Finder _option(String text) => find.widgetWithText(FilterChip, text);

bool _selected(WidgetTester tester, Finder finder) =>
    tester.widget<FilterChip>(finder).selected;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('one id with two names is one choice for each server', (
    tester,
  ) async {
    final app = await start(tester);
    final (home, _) = await _servers(app);
    await openLibrary(tester, app);
    await openFilters(tester);

    expect(_option('Standard, 1'), findsOneWidget);
    expect(_option('Live, 1'), findsOneWidget);
    expect(_option('Deep, 1'), findsNWidgets(2));
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Cabin'), findsWidgets);

    await _tap(tester, _option('Standard, 1'));
    expect(_selected(tester, _option('Standard, 1')), isTrue);
    expect(_selected(tester, _option('Live, 1')), isFalse);
    await closeSheet(tester);

    expect(shown(tester, _titles), ['Alpha']);
    expect(find.text('Metadata profile: Standard (Home)'), findsOneWidget);
    final view = await app.services.preferences.view(
      await app.activeProfile,
      MediaKind.movie,
    );
    expect(view.filters.facets[facetMetadataProfile], {
      InstanceOptionId(home, 1).facetValue,
    });
    await app.stop(tester);
  });

  testWidgets('a saved bare id still covers every server until one is left', (
    tester,
  ) async {
    final app = await start(tester);
    final profile = await app.activeProfile;
    final (_, cabin) = await _servers(app);
    await app.services.preferences.saveSavedFilters(
      profile,
      MediaKind.movie,
      const SavedFilters([
        SavedFilter(
          name: 'Old',
          filters: LibraryFilters(
            facets: {
              facetMetadataProfile: {'1'},
            },
          ),
        ),
      ]),
    );
    await openLibrary(tester, app);
    await _tap(tester, _option('Old'));
    expect(_selected(tester, _option('Old')), isTrue);
    await openFilters(tester);

    expect(_selected(tester, _option('Standard, 1')), isTrue);
    expect(_selected(tester, _option('Live, 1')), isTrue);
    await closeSheet(tester);
    expect(shown(tester, _titles), ['Alpha', 'Delta']);
    expect(find.text('Metadata profile: Standard (Home)'), findsOneWidget);
    expect(find.text('Metadata profile: Live (Cabin)'), findsOneWidget);

    await _tap(
      tester,
      find.byTooltip('Remove filter Metadata profile: Standard (Home)'),
    );

    expect(shown(tester, _titles), ['Delta']);
    final view = await app.services.preferences.view(profile, MediaKind.movie);
    expect(view.filters.facets[facetMetadataProfile], {
      InstanceOptionId(cabin, 1).facetValue,
    });
    await app.stop(tester);
  });

  testWidgets('a stored bare id of one server reads as that profile', (
    tester,
  ) async {
    final app = await start(tester);
    final profile = await app.activeProfile;
    await addServer(
      app,
      'Home',
      _server({'Alpha': 1, 'Beta': 2}, {1: 'Standard', 2: 'Deep'}),
    );
    await app.services.preferences.saveView(
      profile,
      MediaKind.movie,
      const LibraryView(
        filters: LibraryFilters(
          facets: {
            facetMetadataProfile: {'2'},
          },
        ),
      ),
    );
    await openLibrary(tester, app);

    expect(shown(tester, _titles), ['Beta']);
    expect(find.text('Metadata profile: Deep'), findsOneWidget);
    await openFilters(tester);
    expect(_selected(tester, _option('Deep, 1')), isTrue);
    await _tap(tester, _option('Deep, 1'));
    await closeSheet(tester);
    expect(shown(tester, _titles), ['Alpha', 'Beta']);
    await app.stop(tester);
  });
}

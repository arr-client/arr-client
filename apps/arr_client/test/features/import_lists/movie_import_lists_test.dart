library;

import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/features/import_lists/import_lists_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../home/support.dart' show openServiceMore;
import 'movie_support.dart';

const _tmdb = ImportList(
  id: 1,
  name: 'Popular on TMDb',
  implementation: 'TMDb Popular',
  kind: ImportListKind.tmdb,
  addsAutomatically: true,
  searchesForMissing: true,
  monitor: MonitorOption(id: 'movieAndCollection', label: _movieAndCollection),
  rootFolder: '/movies',
  qualityProfile: 'Any',
);

const _stevenlu = ImportList(
  id: 2,
  name: 'Stevenlu picks',
  implementation: 'StevenLu List',
  kind: ImportListKind.other,
  enabled: false,
  addsAutomatically: false,
  searchesForMissing: false,
  monitor: MonitorOption(id: 'none', label: _none),
  rootFolder: '/movies',
);

String _movieAndCollection(BuildContext context) => 'Movie and collection';

String _none(BuildContext context) => 'None';

Future<MovieListsHarness> _start(
  WidgetTester tester, {
  List<ImportList> lists = const [_tmdb, _stevenlu],
  Size size = const Size(400, 1800),
  double textScale = 1,
  bool trueBlack = false,
  ServiceFailure? failure,
}) async {
  final home = await MovieListsHarness.start(tester, size: size);
  home.lists
    ..lists = lists
    ..listFailure = failure;
  await home.pump(
    tester,
    textScale: textScale,
    trueBlack: trueBlack,
    at: instanceImportListsLocation(home.instanceId),
  );
  return home;
}

Color? _colorOf(WidgetTester tester, String text) => tester
    .widget<Material>(
      find.ancestor(of: find.text(text), matching: find.byType(Material)).first,
    )
    .color;

void main() {
  testWidgets('says what each movie list is and what it does', (tester) async {
    final semantics = tester.ensureSemantics();
    final home = await _start(tester);

    expect(find.byType(ImportListsScreen), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Adds automatically\. Popular on TMDb\. Source: TMDb Popular\. '
          r'New movies are monitored: Movie and collection\. '
          r'Searches for a movie when it is added\. '
          r'Quality profile: Any\. Adds to /movies$',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Disabled\. Stevenlu picks\. Source: StevenLu List\. '
          r'New movies are monitored: None\. '
          r'Does not search when a movie is added\. Adds to /movies$',
        ),
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.sync), findsOneWidget);
    expect(find.byIcon(Icons.pause_circle_outline), findsOneWidget);
    expect(find.textContaining('Series type'), findsNothing);
    expect(find.textContaining('season'), findsNothing);
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('says it is read only and offers nothing that changes a list', (
    tester,
  ) async {
    final home = await _start(tester);

    expect(find.textContaining('takes movies from'), findsOneWidget);
    expect(find.textContaining('This screen only shows them'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(Switch), findsNothing);
    expect(
      find.descendant(
        of: find.byType(ImportListsScreen),
        matching: find.byType(IconButton),
      ),
      findsOneWidget,
    );
    expect(home.lists.listReads, 1);
    await home.stop(tester);
  });

  testWidgets('colours the states from the shared status colours', (
    tester,
  ) async {
    final home = await _start(tester);
    final context = tester.element(find.byType(ImportListsScreen));
    final tones = ServiceStatusColors.of(context);

    expect(_colorOf(tester, 'Adds automatically'), tones.connected.container);
    expect(_colorOf(tester, 'Disabled'), tones.warning.container);
    await home.stop(tester);
  });

  testWidgets('a list that is on but adds nothing by itself says so', (
    tester,
  ) async {
    final home = await _start(
      tester,
      lists: const [
        ImportList(
          id: 3,
          name: 'By hand',
          kind: ImportListKind.trakt,
          addsAutomatically: false,
          searchesForMissing: false,
        ),
      ],
    );
    final context = tester.element(find.byType(ImportListsScreen));
    final tones = ServiceStatusColors.of(context);

    expect(find.text('Does not add automatically'), findsOneWidget);
    expect(find.byIcon(Icons.sync_disabled), findsOneWidget);
    expect(
      _colorOf(tester, 'Does not add automatically'),
      tones.neutral.container,
    );
    expect(find.text('Source: Trakt'), findsOneWidget);
    expect(find.textContaining('Quality profile'), findsNothing);
    expect(find.textContaining('Adds to'), findsNothing);
    expect(find.textContaining('New movies are monitored'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('names the kind of a TMDb list the server gave no name for', (
    tester,
  ) async {
    final home = await _start(
      tester,
      lists: const [
        ImportList(
          id: 4,
          name: 'Mystery',
          kind: ImportListKind.tmdb,
          addsAutomatically: true,
          searchesForMissing: false,
        ),
      ],
    );

    expect(find.text('Source: TMDb'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('says so when Radarr has no list', (tester) async {
    final home = await _start(tester, lists: const []);

    expect(find.text('Radarr has no import lists.'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a failed read is said and can be tried again', (tester) async {
    final home = await _start(tester, failure: const Unreachable());

    expect(find.text('Popular on TMDb'), findsNothing);
    final retry = find.descendant(
      of: find.byType(ImportListsScreen),
      matching: find.text('Retry'),
    );
    expect(retry, findsOneWidget);
    expect(
      tester
          .getSize(
            find.descendant(
              of: find.byType(ImportListsScreen),
              matching: find.widgetWithText(TextButton, 'Retry'),
            ),
          )
          .height,
      greaterThanOrEqualTo(48),
    );

    home.lists.listFailure = null;
    await tester.tap(retry);
    await tester.pumpAndSettle();

    expect(find.text('Popular on TMDb'), findsOneWidget);
    expect(home.lists.listReads, 2);
    await home.stop(tester);
  });

  testWidgets('the refresh button reads the lists again', (tester) async {
    final home = await _start(tester);

    await tester.tap(find.byTooltip('Refresh').last);
    await tester.pumpAndSettle();

    expect(home.lists.listReads, 2);
    await home.stop(tester);
  });

  testWidgets('the Radarr page leads to the lists', (tester) async {
    final home = await MovieListsHarness.start(tester);
    await home.pump(tester, at: serviceLocation(home.instanceId));
    await openServiceMore(tester);

    final row = find.widgetWithText(ListTile, 'Import lists');
    expect(row, findsOneWidget);
    expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(find.byType(ImportListsScreen), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a Radarr that cannot list import lists shows no entry', (
    tester,
  ) async {
    final home = await MovieListsHarness.start(
      tester,
      lookup: FakeRadarrLookupWithoutLists(),
    );
    await home.pump(tester, at: serviceLocation(home.instanceId));
    await openServiceMore(tester);

    expect(find.text('Import lists'), findsNothing);
    await home.stop(tester);
  });

  for (final (width, scale, trueBlack) in [
    (320.0, 1.0, false),
    (320.0, 2.0, false),
    (320.0, 2.0, true),
    (412.0, 1.0, false),
  ]) {
    testWidgets('is accessible at $width dp and ${scale * 100}% text'
        '${trueBlack ? ' in true black' : ''}', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _start(
        tester,
        size: Size(width, 900),
        textScale: scale,
        trueBlack: trueBlack,
      );

      expect(tester.takeException(), isNull);
      await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
      semantics.dispose();
      await home.stop(tester);
    });
  }

  testWidgets('the Radarr page entry is accessible', (tester) async {
    final semantics = tester.ensureSemantics();
    final home = await MovieListsHarness.start(
      tester,
      size: const Size(320, 900),
    );
    await home.pump(tester, at: serviceLocation(home.instanceId), textScale: 2);

    expect(tester.takeException(), isNull);
    await expectAccessibleThroughout(tester);
    semantics.dispose();
    await home.stop(tester);
  });
}

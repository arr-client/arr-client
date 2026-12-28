library;

import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/features/import_lists/import_lists_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../discover/support.dart';
import '../home/support.dart' show openServiceMore;

const _trakt = ImportList(
  id: 1,
  name: 'Popular on Trakt',
  implementation: 'Trakt Popular List',
  kind: ImportListKind.trakt,
  addsAutomatically: false,
  searchesForMissing: false,
  seasonFolders: false,
  seriesType: SeriesType.standard,
  monitor: MonitorOption(id: 'none', label: _monitorNone),
  rootFolder: '/tv',
);

const _weekly = ImportList(
  id: 2,
  name: 'Weekly picks',
  implementation: 'Custom List',
  kind: ImportListKind.advanced,
  addsAutomatically: true,
  searchesForMissing: true,
  seasonFolders: true,
  seriesType: SeriesType.anime,
  monitor: MonitorOption(id: 'future', label: _monitorFuture),
  rootFolder: '/anime',
);

String _monitorNone(BuildContext context) => 'No episodes';

String _monitorFuture(BuildContext context) => 'Future episodes';

Future<DiscoverHarness> _start(
  WidgetTester tester, {
  List<ImportList> lists = const [_trakt, _weekly],
  Size size = const Size(400, 1800),
  double textScale = 1,
  bool trueBlack = false,
  ServiceFailure? failure,
}) async {
  final home = await DiscoverHarness.start(
    tester,
    withSeerr: false,
    size: size,
  );
  home.lookup
    ..lists = lists
    ..listFailure = failure;
  await home.pump(
    tester,
    textScale: textScale,
    at: instanceImportListsLocation(home.sonarrId),
  );
  return home;
}

Color? _colorOf(WidgetTester tester, String text) => tester
    .widget<Material>(
      find.ancestor(of: find.text(text), matching: find.byType(Material)).first,
    )
    .color;

void main() {
  testWidgets('says what each list is and what it does', (tester) async {
    final semantics = tester.ensureSemantics();
    final home = await _start(tester);

    expect(find.byType(ImportListsScreen), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Does not add automatically\. Popular on Trakt\. '
          r'Source: Trakt Popular List\. '
          r'New shows are monitored: No episodes\. '
          r'Does not search for missing episodes\. Series type: Standard\. '
          r'No season folders\. Adds to /tv$',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Adds automatically\. Weekly picks\. Source: Custom List\. '
          r'New shows are monitored: Future episodes\. '
          r'Searches for missing episodes\. Series type: Anime\. '
          r'Uses season folders\. Adds to /anime$',
        ),
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.sync), findsOneWidget);
    expect(find.byIcon(Icons.sync_disabled), findsOneWidget);
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('says it is read only and offers nothing that changes a list', (
    tester,
  ) async {
    final home = await _start(tester);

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
    expect(home.lookup.listReads, 1);
    await home.stop(tester);
  });

  testWidgets('colours the two states from the shared status colours', (
    tester,
  ) async {
    final home = await _start(tester);
    final context = tester.element(find.byType(ImportListsScreen));
    final tones = ServiceStatusColors.of(context);

    expect(_colorOf(tester, 'Adds automatically'), tones.connected.container);
    expect(
      _colorOf(tester, 'Does not add automatically'),
      tones.neutral.container,
    );
    await home.stop(tester);
  });

  testWidgets('falls back to the kind when the server names no source', (
    tester,
  ) async {
    final home = await _start(
      tester,
      lists: const [
        ImportList(
          id: 3,
          name: 'Mystery',
          kind: ImportListKind.plex,
          addsAutomatically: false,
          searchesForMissing: false,
          seasonFolders: false,
          seriesType: SeriesType.unknown,
        ),
      ],
    );

    expect(find.text('Source: Plex'), findsOneWidget);
    expect(find.textContaining('Series type'), findsNothing);
    expect(find.textContaining('Adds to'), findsNothing);
    expect(find.textContaining('New shows are monitored'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('says so when Sonarr has no list', (tester) async {
    final home = await _start(tester, lists: const []);

    expect(find.text('Sonarr has no import lists.'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a failed read is said and can be tried again', (tester) async {
    final home = await _start(tester, failure: const Unreachable());

    expect(find.text('Popular on Trakt'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
    expect(
      tester.getSize(find.widgetWithText(TextButton, 'Retry')).height,
      greaterThanOrEqualTo(48),
    );

    home.lookup.listFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Popular on Trakt'), findsOneWidget);
    expect(home.lookup.listReads, 2);
    await home.stop(tester);
  });

  testWidgets('the refresh button reads the lists again', (tester) async {
    final home = await _start(tester);

    await tester.tap(find.byTooltip('Refresh').last);
    await tester.pumpAndSettle();

    expect(home.lookup.listReads, 2);
    await home.stop(tester);
  });

  testWidgets('the Sonarr page leads to the lists', (tester) async {
    final home = await DiscoverHarness.start(tester, withSeerr: false);
    await home.pump(tester, at: serviceLocation(home.sonarrId));
    await openServiceMore(tester);

    await tester.tap(find.text('Import lists'));
    await tester.pumpAndSettle();

    expect(find.byType(ImportListsScreen), findsOneWidget);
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
}

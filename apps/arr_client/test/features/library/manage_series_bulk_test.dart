library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../text_fits.dart';
import 'manage_test.dart'
    show
        FakeCommands,
        ManagedLibrary,
        app,
        button,
        choose,
        commandsOf,
        enabled,
        libraries,
        module,
        openSelection,
        options,
        start,
        tap;

Series _show(
  String instance,
  int id,
  String title, {
  SeriesType type = SeriesType.standard,
}) => Series(
  ref: ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: id),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: true,
  state: ItemState.downloaded,
  year: 2020 + id,
  qualityProfileId: 1,
  tagIds: const {5},
  path: '/data/tv/$title',
  seriesType: type,
  seasonFolder: true,
  monitorNewItems: MonitorNewItems.all,
);

const _longTag = 'films the whole family likes to watch';

const _options = [
  ...options,
  ServerOption(kind: ServerOptionKind.tag, id: 9, label: _longTag),
];

Future<String> _addShows(
  WidgetTester tester, {
  List<ServerOption> serverOptions = options,
}) async {
  libraries.clear();
  commandsOf.clear();
  final library = libraries['Shows'] = ManagedLibrary(
    itemKind: MediaKind.series,
    serverOptions: serverOptions,
  );
  commandsOf['Shows'] = FakeCommands();
  final id = await app.add(module, 'Shows');
  library.items = [
    _show(id, 1, 'Alpha Show'),
    _show(id, 2, 'Beta Show'),
    _show(id, 3, 'Gamma Show'),
  ];
  await openSelection(tester);
  return id;
}

Future<void> _selectTwo(WidgetTester tester) async {
  await tester.longPress(find.text('Alpha Show'));
  await tester.pumpAndSettle();
  await tap(tester, find.text('Gamma Show'));
}

void main() {
  group('editing selected series', () {
    testWidgets('offers the series fields, each at no change', (tester) async {
      await start(tester);
      await _addShows(tester);
      await _selectTwo(tester);

      await tap(tester, button('Edit'));

      expect(find.text('Edit 2 titles on Shows'), findsOneWidget);
      for (final label in [
        'Monitoring',
        'Monitor new seasons',
        'Series type',
        'Use season folders',
        'Quality profile',
        'Tags',
      ]) {
        final field = find.widgetWithText(InputDecorator, label);
        expect(field, findsOneWidget, reason: label);
        expect(
          find.descendant(of: field, matching: find.text('No change')),
          findsOneWidget,
          reason: label,
        );
      }
      expect(enabled(tester, 'Review changes'), isFalse);
      expect(find.byType(TextField), findsNothing);
      expect(find.textContaining('Root folder'), findsNothing);
      expect(find.textContaining('Move files'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('sends the chosen fields once and none of the others', (
      tester,
    ) async {
      await start(tester);
      final id = await _addShows(tester);
      final library = libraries['Shows']!;
      await _selectTwo(tester);
      await tap(tester, button('Edit'));

      await choose(tester, 'Series type', 'Anime');
      await choose(tester, 'Use season folders', 'Do not use season folders');
      await choose(tester, 'Monitor new seasons', 'No new seasons');
      await tap(tester, button('Review changes'));

      expect(find.text('Change 2 titles?'), findsOneWidget);
      expect(find.text('2 titles on Shows'), findsOneWidget);
      expect(
        find.text(
          'Series type is set to Anime.\n'
          'No new seasons are monitored.\n'
          'Season folders are turned off.\n'
          'Paths, folders and files on disk are not changed.',
        ),
        findsOneWidget,
      );
      expect(library.bulkEdits, isEmpty);
      final listed = library.listed;
      await tap(tester, button('Change 2 titles'));

      final (refs, changes) = library.bulkEdits.single;
      expect(refs, [
        ItemRef(instanceId: id, kind: MediaKind.series, remoteId: 1),
        ItemRef(instanceId: id, kind: MediaKind.series, remoteId: 3),
      ]);
      expect(changes.seriesType, SeriesType.anime);
      expect(changes.seasonFolder, isFalse);
      expect(changes.monitorNewItems, MonitorNewItems.none);
      expect(changes.monitored, isNull);
      expect(changes.qualityProfileId, isNull);
      expect(changes.tagIds, isNull);
      expect(
        find.text('Shows accepted the change to 2 titles.'),
        findsOneWidget,
      );
      expect(library.listed, listed + 1);
      await app.stop(tester);
    });

    testWidgets('sends nothing when the confirmation is refused', (
      tester,
    ) async {
      await start(tester);
      await _addShows(tester);
      await _selectTwo(tester);
      await tap(tester, button('Edit'));

      await choose(tester, 'Series type', 'Daily');
      await tap(tester, button('Review changes'));
      await tap(tester, button('Cancel').last);

      expect(libraries['Shows']!.bulkEdits, isEmpty);
      await app.stop(tester);
    });

    testWidgets('has nothing to review after a field is put back', (
      tester,
    ) async {
      await start(tester);
      await _addShows(tester);
      await _selectTwo(tester);
      await tap(tester, button('Edit'));

      await choose(tester, 'Use season folders', 'Use season folders');
      expect(enabled(tester, 'Review changes'), isTrue);
      await choose(tester, 'Use season folders', 'No change');
      expect(enabled(tester, 'Review changes'), isFalse);
      await app.stop(tester);
    });

    testWidgets('says which series may not have been changed', (tester) async {
      await start(tester);
      await _addShows(tester);
      libraries['Shows']!.writeFailure = const OutcomeUnknown();
      await _selectTwo(tester);
      await tap(tester, button('Edit'));

      await choose(tester, 'Series type', 'Daily');
      await tap(tester, button('Review changes'));
      final listed = libraries['Shows']!.listed;
      await tap(tester, button('Change 2 titles'));

      expect(find.text('2 titles may not have been changed'), findsOneWidget);
      expect(find.text('Alpha Show (2021)\nGamma Show (2023)'), findsOneWidget);
      expect(libraries['Shows']!.bulkEdits, hasLength(1));
      expect(libraries['Shows']!.listed, listed + 1);
      await app.stop(tester);
    });

    testWidgets('lists the series that were refused', (tester) async {
      await start(tester);
      await _addShows(tester);
      libraries['Shows']!.writeFailure = const Validation(['Not allowed']);
      await _selectTwo(tester);
      await tap(tester, button('Edit'));

      await choose(tester, 'Series type', 'Daily');
      await tap(tester, button('Review changes'));
      await tap(tester, button('Change 2 titles'));

      expect(find.text('2 titles were not changed'), findsOneWidget);
      expect(find.textContaining('Not allowed'), findsOneWidget);
      expect(libraries['Shows']!.bulkEdits, hasLength(1));
      await app.stop(tester);
    });
  });

  for (final (mode, brightness, trueBlack) in [
    ('light', Brightness.light, false),
    ('dark', Brightness.dark, false),
    ('true black', Brightness.dark, true),
  ]) {
    testWidgets('the series editor fits 200% text on 320 dp, $mode', (
      tester,
    ) async {
      tester.platformDispatcher
        ..textScaleFactorTestValue = 2
        ..platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await start(tester, const Size(320, 640));
      if (trueBlack) {
        await app.services.preferences.setThemeMode(AppThemeMode.dark);
        await app.services.preferences.setTrueBlack(true);
      }
      await _addShows(tester, serverOptions: _options);
      final semantics = tester.ensureSemantics();

      Future<void> check() async {
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
      }

      await tester.longPress(find.text('Alpha Show'));
      await tester.pumpAndSettle();
      await tap(tester, button('Edit'));
      await check();
      await choose(tester, 'Series type', 'Anime');
      await choose(tester, 'Use season folders', 'Do not use season folders');
      await choose(tester, 'Tags', 'Add tags');
      await tap(tester, find.widgetWithText(FilterChip, _longTag));
      expectChipLabelsFit(['kids', _longTag]);
      await check();
      await tap(tester, button('Review changes'));
      await check();
      await tap(tester, button('Cancel').last);
      semantics.dispose();
      await app.stop(tester);
    });
  }
}

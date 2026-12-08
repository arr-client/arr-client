library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../text_fits.dart';
import 'manage_test.dart'
    show
        ManagedLibrary,
        app,
        button,
        choose,
        commandsOf,
        enabled,
        FakeCommands,
        libraries,
        module,
        navigatorOf,
        options,
        pumpSome,
        start,
        tap,
        ticked;

const _folder = '/data/tv/Example Show (2020)';

Series _series(
  String instance, {
  MonitorNewItems monitorNewItems = MonitorNewItems.all,
  String? path = _folder,
  int files = 12,
  int size = 3 << 30,
}) => Series(
  ref: ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: 1),
  title: 'Example Show',
  sortTitle: 'example show',
  monitored: true,
  state: ItemState.downloaded,
  year: 2020,
  qualityProfileId: 1,
  tagIds: const {5},
  path: path,
  sizeOnDisk: size,
  episodeFileCount: files,
  seriesType: SeriesType.standard,
  seasonFolder: true,
  monitorNewItems: monitorNewItems,
);

const _longTag = 'films the whole family likes to watch';

const _options = [
  ...options,
  ServerOption(kind: ServerOptionKind.tag, id: 9, label: _longTag),
];

Future<String> _addSeries(
  WidgetTester tester, {
  List<ServerOption> serverOptions = options,
  MonitorNewItems monitorNewItems = MonitorNewItems.all,
  String? path = _folder,
  int files = 12,
  int size = 3 << 30,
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
    _series(
      id,
      monitorNewItems: monitorNewItems,
      path: path,
      files: files,
      size: size,
    ),
  ];
  await app.pump(tester);
  return id;
}

ItemRef _ref(String id) =>
    ItemRef(instanceId: id, kind: MediaKind.series, remoteId: 1);

Future<(String, bool Function())> _openEdit(
  WidgetTester tester, {
  MonitorNewItems monitorNewItems = MonitorNewItems.all,
}) async {
  final id = await _addSeries(tester, monitorNewItems: monitorNewItems);
  var closed = false;
  navigatorOf(id).openEdit(_ref(id)).then((_) => closed = true).ignore();
  await tester.pumpAndSettle();
  return (id, () => closed);
}

Future<(String, bool Function())> _openDelete(
  WidgetTester tester, {
  String? path = _folder,
  int files = 12,
  int size = 3 << 30,
}) async {
  final id = await _addSeries(tester, path: path, files: files, size: size);
  var closed = false;
  navigatorOf(id).openDelete(_ref(id)).then((_) => closed = true).ignore();
  await tester.pumpAndSettle();
  return (id, () => closed);
}

void main() {
  group('editing a series', () {
    testWidgets('offers the fields of Sonarr, and the folder to read only', (
      tester,
    ) async {
      await start(tester);
      await _openEdit(tester);

      expect(find.text('Edit Example Show (2020)'), findsOneWidget);
      for (final label in [
        'Quality profile',
        'Series type',
        'Monitor new seasons',
      ]) {
        expect(find.widgetWithText(InputDecorator, label), findsOneWidget);
      }
      expect(find.widgetWithText(SwitchListTile, 'Monitored'), findsOneWidget);
      expect(
        find.widgetWithText(SwitchListTile, 'Use season folders'),
        findsOneWidget,
      );
      expect(find.widgetWithText(FilterChip, 'kids'), findsOneWidget);
      expect(find.text('Series folder'), findsOneWidget);
      expect(find.text(_folder), findsOneWidget);
      expect(
        find.text(
          'The folder is set on Shows. This app never changes it and never '
          'moves files.',
        ),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(EditableText), findsNothing);
      expect(enabled(tester, 'Save changes'), isFalse);
      await app.stop(tester);
    });

    testWidgets('sends the new seasons choice and nothing else', (
      tester,
    ) async {
      await start(tester);
      final (id, closed) = await _openEdit(tester);

      await choose(tester, 'Monitor new seasons', 'No new seasons');
      await tap(tester, button('Save changes'));

      final (ref, changes) = libraries['Shows']!.edits.single;
      expect(ref, _ref(id));
      expect(changes.monitorNewItems, MonitorNewItems.none);
      expect(changes.monitored, isNull);
      expect(changes.qualityProfileId, isNull);
      expect(changes.tagIds, isNull);
      expect(changes.seriesType, isNull);
      expect(changes.seasonFolder, isNull);
      expect(closed(), isTrue);
      await app.stop(tester);
    });

    testWidgets('does not offer the new seasons choice a server lacks', (
      tester,
    ) async {
      await start(tester);
      await _openEdit(tester, monitorNewItems: MonitorNewItems.unknown);

      expect(find.text('Monitor new seasons'), findsNothing);
      expect(find.text('Series type'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('sends nothing when nothing changed', (tester) async {
      await start(tester);
      final (_, closed) = await _openEdit(tester);

      expect(enabled(tester, 'Save changes'), isFalse);
      await tap(tester, find.byTooltip('Close'));

      expect(libraries['Shows']!.edits, isEmpty);
      expect(find.text('Discard changes?'), findsNothing);
      expect(closed(), isTrue);
      await app.stop(tester);
    });

    testWidgets('asks before the close of an edit that has changes', (
      tester,
    ) async {
      await start(tester);
      final (_, closed) = await _openEdit(tester);

      await tap(tester, find.widgetWithText(SwitchListTile, 'Monitored'));
      await tap(tester, find.byTooltip('Close'));

      expect(find.text('Discard changes?'), findsOneWidget);
      expect(
        find.text('Your changes to Example Show (2020) are not saved.'),
        findsOneWidget,
      );
      expect(closed(), isFalse);

      await tap(tester, button('Keep editing'));
      expect(find.text('Discard changes?'), findsNothing);
      expect(closed(), isFalse);
      expect(enabled(tester, 'Save changes'), isTrue);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);

      await tap(tester, button('Discard changes'));
      expect(closed(), isTrue);
      expect(libraries['Shows']!.edits, isEmpty);
      await app.stop(tester);
    });

    testWidgets('does not close under a tap outside while it has changes', (
      tester,
    ) async {
      await start(tester);
      final (_, closed) = await _openEdit(tester);

      await tap(tester, find.widgetWithText(SwitchListTile, 'Monitored'));
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(find.text('Discard changes?'), findsOneWidget);
      expect(closed(), isFalse);
      await app.stop(tester);
    });

    testWidgets('is sent once while it waits for the answer', (tester) async {
      await start(tester);
      final (_, closed) = await _openEdit(tester);
      final library = libraries['Shows']!..writeGate = Completer();

      await tap(tester, find.widgetWithText(SwitchListTile, 'Monitored'));
      await tester.tap(button('Save changes'));
      await tester.pump();
      await tester.tap(button('Save changes'), warnIfMissed: false);
      await tester.binding.handlePopRoute();
      await pumpSome(tester);

      expect(find.text('Discard changes?'), findsNothing);
      expect(closed(), isFalse);
      library.writeGate!.complete();
      await tester.pumpAndSettle();
      expect(library.edits, hasLength(1));
      expect(closed(), isTrue);
      await app.stop(tester);
    });

    for (final (failure, said) in const <(ServiceFailure, String)>[
      (Validation(['Quality profile is in use']), 'Quality profile is in use'),
      (Conflict(['Series is being moved']), 'Series is being moved'),
    ]) {
      testWidgets('shows what ${failure.runtimeType} says and stays open', (
        tester,
      ) async {
        await start(tester);
        final (_, closed) = await _openEdit(tester);
        final library = libraries['Shows']!..writeFailure = failure;

        await tap(tester, find.widgetWithText(SwitchListTile, 'Monitored'));
        await tap(tester, button('Save changes'));

        expect(find.textContaining(said, findRichText: true), findsWidgets);
        expect(library.edits, hasLength(1));
        expect(closed(), isFalse);
        expect(enabled(tester, 'Save changes'), isTrue);
        await app.stop(tester);
      });
    }
  });

  group('deleting a series', () {
    testWidgets('names it, its folder, files and size, all choices off', (
      tester,
    ) async {
      await start(tester);
      final (_, closed) = await _openDelete(tester);

      expect(find.text('Delete series?'), findsOneWidget);
      expect(find.text('Example Show (2020)'), findsOneWidget);
      expect(find.text('Folder: $_folder'), findsOneWidget);
      expect(find.text('12 episode files, 3.0 GiB'), findsOneWidget);
      expect(ticked(tester, 'Delete files'), isFalse);
      expect(ticked(tester, 'Add import list exclusion'), isFalse);
      expect(
        find.text(
          "The episode files and the folder stay on the server's disk.",
        ),
        findsOneWidget,
      );

      await tap(tester, button('Cancel'));
      expect(closed(), isTrue);
      expect(libraries['Shows']!.deletes, isEmpty);
      await app.stop(tester);
    });

    testWidgets('says in words what deleting the files takes', (tester) async {
      await start(tester);
      final (id, _) = await _openDelete(tester);

      await tap(tester, find.text('Delete files'));

      expect(
        find.text(
          'Permanent: 12 episode files (3.0 GiB) of Example Show (2020) and '
          'the folder $_folder are deleted from the server\'s disk. This '
          'cannot be undone.',
        ),
        findsOneWidget,
      );
      await tap(tester, find.text('Add import list exclusion'));
      await tap(tester, button('Delete series'));

      expect(libraries['Shows']!.deletes, [(_ref(id), true, true)]);
      await app.stop(tester);
    });

    testWidgets('says one episode file in the singular', (tester) async {
      await start(tester);
      await _openDelete(tester, files: 1, size: 1 << 20);
      expect(find.text('1 episode file, 1.0 MiB'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('sends files and exclusion off unless chosen', (tester) async {
      await start(tester);
      final (id, closed) = await _openDelete(tester);

      await tap(tester, button('Delete series'));

      expect(libraries['Shows']!.deletes, [(_ref(id), false, false)]);
      expect(closed(), isTrue);
      await app.stop(tester);
    });

    testWidgets('shows what the server says and does not offer it again', (
      tester,
    ) async {
      await start(tester);
      final (_, closed) = await _openDelete(tester);
      libraries['Shows']!.writeFailure = const Validation(['Path is in use']);

      await tap(tester, button('Delete series'));

      expect(find.textContaining('Path is in use'), findsOneWidget);
      expect(find.text('Delete series'), findsNothing);
      expect(libraries['Shows']!.deletes, hasLength(1));
      expect(closed(), isFalse);
      await tap(tester, button('Close'));
      expect(closed(), isTrue);
      await app.stop(tester);
    });
  });

  for (final (mode, brightness, trueBlack) in [
    ('light', Brightness.light, false),
    ('dark', Brightness.dark, false),
    ('true black', Brightness.dark, true),
  ]) {
    testWidgets('edit and delete of a series fit 200% text on 320 dp, $mode', (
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
      final id = await _addSeries(tester, serverOptions: _options);
      final semantics = tester.ensureSemantics();

      Future<void> check() async {
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
      }

      navigatorOf(id).openEdit(_ref(id)).ignore();
      await tester.pumpAndSettle();
      await tap(tester, find.widgetWithText(FilterChip, _longTag));
      expectChipLabelsFit(['kids', _longTag]);
      await check();
      await tap(tester, find.widgetWithText(SwitchListTile, 'Monitored'));
      await tap(tester, find.byTooltip('Close'));
      await check();
      await tap(tester, button('Discard changes'));

      navigatorOf(id).openDelete(_ref(id)).ignore();
      await tester.pumpAndSettle();
      await check();
      await tap(tester, find.text('Delete files'));
      await check();
      await tap(tester, button('Cancel'));
      semantics.dispose();
      await app.stop(tester);
    });
  }
}

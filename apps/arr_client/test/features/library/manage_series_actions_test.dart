library;

import 'dart:async';

import 'package:arr_client/features/library/library_source.dart';
import 'package:arr_client/features/library/library_view_body.dart';
import 'package:arr_client/features/library/manage/selection_actions.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'manage_test.dart'
    show
        FakeCommands,
        ManagedLibrary,
        addServer,
        app,
        button,
        commandsOf,
        enabled,
        libraries,
        module,
        openSelection,
        options,
        start,
        tap,
        ticked;

class BulkLibrary extends ManagedLibrary implements LibraryBulk {
  BulkLibrary({super.serverOptions}) : super(itemKind: MediaKind.series) {
    monitorOptions = [
      MonitorOption(
        id: 'all',
        label: (_) => 'All episodes',
        description: (_) => 'Monitor all episodes except specials',
      ),
      MonitorOption(
        id: 'future',
        label: (_) => 'Future episodes',
        description: (_) => 'Monitor episodes that have not aired yet',
      ),
      MonitorOption(
        id: 'none',
        label: (_) => 'None',
        description: (_) => 'Unmonitor all episodes',
      ),
    ];
  }

  @override
  List<MonitorOption> get bulkMonitorOptions => monitorOptions;

  final monitorings = <(List<ItemRef>, String)>[];
  final renames = <List<ItemRef>>[];
  final bulkDeletes = <(List<ItemRef>, bool, bool)>[];

  Future<Result<void, ServiceFailure>> _answer() async {
    await writeGate?.future;
    final failure = writeFailure;
    return failure == null ? const Ok(null) : Err(failure);
  }

  @override
  ServiceResult<void> bulkMonitoring(List<ItemRef> refs, String optionId) {
    monitorings.add((refs, optionId));
    return _answer();
  }

  @override
  ServiceResult<void> bulkRename(List<ItemRef> refs) {
    renames.add(refs);
    return _answer();
  }

  @override
  ServiceResult<void> bulkDelete(
    List<ItemRef> refs, {
    required bool deleteFiles,
    required bool addImportExclusion,
  }) {
    bulkDeletes.add((refs, deleteFiles, addImportExclusion));
    return _answer();
  }
}

Series _show(String instance, int id, String title) => Series(
  ref: ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: id),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: true,
  state: ItemState.downloaded,
  year: 2020 + id,
  qualityProfileId: 1,
  path: '/data/tv/$title',
  sizeOnDisk: 1 << 30,
  episodeFileCount: 10 * id,
);

Future<String> _addLibrary(String name) async {
  final library = libraries[name] = BulkLibrary(serverOptions: options);
  commandsOf[name] = FakeCommands();
  final id = await app.add(module, name);
  library.items = [
    _show(id, 1, 'Alpha Show'),
    _show(id, 2, 'Beta Show'),
    _show(id, 3, 'Gamma Show'),
  ];
  return id;
}

Future<String> _addShows(WidgetTester tester) async {
  final id = await _addLibrary('Shows');
  await openSelection(tester);
  return id;
}

BulkLibrary _shows([String name = 'Shows']) => libraries[name]! as BulkLibrary;

Future<void> _selectTwo(WidgetTester tester) async {
  await tester.longPress(find.text('Alpha Show'));
  await tester.pumpAndSettle();
  await tap(tester, find.text('Gamma Show'));
}

ItemRef _ref(String id, int remoteId) =>
    ItemRef(instanceId: id, kind: MediaKind.series, remoteId: remoteId);

void main() {
  group('the selection bar', () {
    testWidgets('offers monitoring, rename and delete for series of Sonarr', (
      tester,
    ) async {
      await start(tester);
      await _addShows(tester);
      await _selectTwo(tester);

      for (final label in ['Edit', 'Monitoring', 'Rename files', 'Delete']) {
        expect(button(label), findsOneWidget, reason: label);
        expect(enabled(tester, label), isTrue, reason: label);
      }
      await app.stop(tester);
    });

    testWidgets('does not offer them for a library without the capability', (
      tester,
    ) async {
      await start(tester);
      await addServer('Films', ['Alpha', 'Beta']);
      await openSelection(tester);
      await tester.longPress(find.text('Alpha'));
      await tester.pumpAndSettle();

      expect(button('Edit'), findsOneWidget);
      expect(button('Monitoring'), findsNothing);
      expect(button('Rename files'), findsNothing);
      expect(button('Delete'), findsNothing);
      await app.stop(tester);
    });
  });

  group('monitoring of selected series', () {
    testWidgets('describes every option and sends nothing before the '
        'confirmation', (tester) async {
      await start(tester);
      await _addShows(tester);
      await _selectTwo(tester);

      await tap(tester, button('Monitoring'));

      expect(find.text('Set monitoring of 2 titles on Shows'), findsOneWidget);
      for (final text in [
        'All episodes',
        'Monitor all episodes except specials',
        'Future episodes',
        'Monitor episodes that have not aired yet',
        'None',
        'Unmonitor all episodes',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(enabled(tester, 'Review changes'), isFalse);
      await tap(tester, find.text('Future episodes'));
      expect(enabled(tester, 'Review changes'), isTrue);
      await tap(tester, button('Review changes'));

      expect(find.text('Set monitoring of 2 titles?'), findsOneWidget);
      expect(find.text('2 titles on Shows'), findsOneWidget);
      expect(
        find.textContaining(
          'Monitoring is set to Future episodes: '
          'Monitor episodes that have not aired yet',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('Paths, folders and files on disk are not changed'),
        findsOneWidget,
      );
      expect(_shows().monitorings, isEmpty);
      await app.stop(tester);
    });

    testWidgets('sends one request with the option and the ids, then '
        'clears the selection', (tester) async {
      await start(tester);
      final id = await _addShows(tester);
      await _selectTwo(tester);
      await tap(tester, button('Monitoring'));
      await tap(tester, find.text('None'));
      await tap(tester, button('Review changes'));
      final listed = _shows().listed;

      await tap(tester, button('Set monitoring of 2 titles'));

      final (refs, option) = _shows().monitorings.single;
      expect(refs, [_ref(id, 1), _ref(id, 3)]);
      expect(option, 'none');
      expect(
        find.text('Shows accepted the monitoring of 2 titles.'),
        findsOneWidget,
      );
      expect(_shows().listed, listed + 1);
      expect(find.text('2 selected'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('sends nothing when the confirmation is refused', (
      tester,
    ) async {
      await start(tester);
      await _addShows(tester);
      await _selectTwo(tester);
      await tap(tester, button('Monitoring'));
      await tap(tester, find.text('All episodes'));
      await tap(tester, button('Review changes'));
      await tap(tester, button('Cancel').last);

      expect(_shows().monitorings, isEmpty);
      await app.stop(tester);
    });

    testWidgets('says which series may not have been changed and reads the '
        'library again', (tester) async {
      await start(tester);
      await _addShows(tester);
      _shows().writeFailure = const OutcomeUnknown();
      await _selectTwo(tester);
      await tap(tester, button('Monitoring'));
      await tap(tester, find.text('All episodes'));
      await tap(tester, button('Review changes'));
      final listed = _shows().listed;
      await tap(tester, button('Set monitoring of 2 titles'));

      expect(find.text('2 titles may not have been changed'), findsOneWidget);
      expect(find.text('Alpha Show (2021)\nGamma Show (2023)'), findsOneWidget);
      expect(_shows().monitorings, hasLength(1));
      expect(_shows().listed, listed + 1);
      await app.stop(tester);
    });

    testWidgets('lists the series that were refused', (tester) async {
      await start(tester);
      await _addShows(tester);
      _shows().writeFailure = const Validation(['Unknown option']);
      await _selectTwo(tester);
      await tap(tester, button('Monitoring'));
      await tap(tester, find.text('All episodes'));
      await tap(tester, button('Review changes'));
      await tap(tester, button('Set monitoring of 2 titles'));

      expect(find.text('2 titles were not changed'), findsOneWidget);
      expect(find.textContaining('Unknown option'), findsOneWidget);
      expect(_shows().monitorings, hasLength(1));
      await app.stop(tester);
    });
  });

  group('renaming the files of selected series', () {
    testWidgets('states plainly that the server renames files on disk', (
      tester,
    ) async {
      await start(tester);
      await _addShows(tester);
      await _selectTwo(tester);

      await tap(tester, button('Rename files'));

      expect(find.text('Rename the files of 2 titles?'), findsOneWidget);
      expect(find.text('2 titles on Shows'), findsOneWidget);
      expect(
        find.textContaining(
          'Shows renames the episode files of these series on its own disk',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('cannot be undone'), findsOneWidget);
      expect(_shows().renames, isEmpty);
      await app.stop(tester);
    });

    testWidgets('sends one request with the ids and says the server does '
        'the work', (tester) async {
      await start(tester);
      final id = await _addShows(tester);
      await _selectTwo(tester);
      await tap(tester, button('Rename files'));
      final listed = _shows().listed;

      await tap(tester, button('Rename the files of 2 titles'));

      expect(_shows().renames.single, [_ref(id, 1), _ref(id, 3)]);
      expect(
        find.textContaining(
          'Shows accepted the renaming of the files of 2 titles and renames '
          'them in the background.',
        ),
        findsOneWidget,
      );
      expect(_shows().listed, listed + 1);
      await app.stop(tester);
    });

    testWidgets('sends nothing when refused', (tester) async {
      await start(tester);
      await _addShows(tester);
      await _selectTwo(tester);
      await tap(tester, button('Rename files'));
      await tap(tester, button('Cancel'));

      expect(_shows().renames, isEmpty);
      await app.stop(tester);
    });

    testWidgets('says which series may not have been changed', (tester) async {
      await start(tester);
      await _addShows(tester);
      _shows().writeFailure = const OutcomeUnknown();
      await _selectTwo(tester);
      await tap(tester, button('Rename files'));
      await tap(tester, button('Rename the files of 2 titles'));

      expect(find.text('2 titles may not have been changed'), findsOneWidget);
      expect(_shows().renames, hasLength(1));
      await app.stop(tester);
    });

    testWidgets('sends once while the request is open', (tester) async {
      await start(tester);
      await _addShows(tester);
      _shows().writeGate = Completer();
      await _selectTwo(tester);
      await tap(tester, button('Rename files'));
      await tester.tap(button('Rename the files of 2 titles'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(enabled(tester, 'Rename files'), isFalse);
      expect(enabled(tester, 'Delete'), isFalse);
      expect(enabled(tester, 'Monitoring'), isFalse);
      expect(_shows().renames, hasLength(1));
      _shows().writeGate!.complete();
      await tester.pumpAndSettle();
      expect(_shows().renames, hasLength(1));
      await app.stop(tester);
    });
  });

  group('deleting selected series', () {
    testWidgets('shows the count and total size and leaves every choice '
        'off', (tester) async {
      await start(tester);
      await _addShows(tester);
      await _selectTwo(tester);

      await tap(tester, button('Delete'));

      expect(find.text('Delete 2 titles?'), findsOneWidget);
      expect(find.text('2 titles on Shows'), findsOneWidget);
      expect(
        find.textContaining('2 titles, 40 episode files, 2.0 GiB on disk'),
        findsOneWidget,
      );
      expect(find.textContaining('This cannot be undone'), findsWidgets);
      expect(ticked(tester, 'Delete files'), isFalse);
      expect(ticked(tester, 'Add import list exclusion'), isFalse);
      expect(find.text("Files stay on the server's disk."), findsOneWidget);
      expect(enabled(tester, 'Delete 2 titles'), isFalse);
      expect(_shows().bulkDeletes, isEmpty);
      await app.stop(tester);
    });

    testWidgets('needs the acknowledgement before it can be confirmed', (
      tester,
    ) async {
      await start(tester);
      await _addShows(tester);
      await _selectTwo(tester);
      await tap(tester, button('Delete'));

      await tap(tester, find.text('I understand that 2 titles are deleted'));

      expect(enabled(tester, 'Delete 2 titles'), isTrue);
      await tap(tester, find.text('I understand that 2 titles are deleted'));
      expect(enabled(tester, 'Delete 2 titles'), isFalse);
      await app.stop(tester);
    });

    testWidgets('sends the series, keeping the files, by default', (
      tester,
    ) async {
      await start(tester);
      final id = await _addShows(tester);
      await _selectTwo(tester);
      await tap(tester, button('Delete'));
      await tap(tester, find.text('I understand that 2 titles are deleted'));
      final listed = _shows().listed;

      await tap(tester, button('Delete 2 titles'));

      final (refs, deleteFiles, exclude) = _shows().bulkDeletes.single;
      expect(refs, [_ref(id, 1), _ref(id, 3)]);
      expect(deleteFiles, isFalse);
      expect(exclude, isFalse);
      expect(
        find.text('Shows accepted the deletion of 2 titles.'),
        findsOneWidget,
      );
      expect(_shows().listed, listed + 1);
      await app.stop(tester);
    });

    testWidgets('warns of the permanent loss of files and sends the '
        'choices', (tester) async {
      await start(tester);
      final id = await _addShows(tester);
      await _selectTwo(tester);
      await tap(tester, button('Delete'));

      await tap(tester, find.text('Delete files'));
      await tap(tester, find.text('Add import list exclusion'));

      expect(
        find.textContaining(
          'Permanent: 40 episode files (2.0 GiB) of these series and their '
          "folders are deleted from the server's disk.",
        ),
        findsOneWidget,
      );
      expect(find.text('Import lists will not add it again.'), findsOneWidget);
      await tap(tester, find.text('I understand that 2 titles are deleted'));
      await tap(tester, button('Delete 2 titles'));

      final (refs, deleteFiles, exclude) = _shows().bulkDeletes.single;
      expect(refs, [_ref(id, 1), _ref(id, 3)]);
      expect(deleteFiles, isTrue);
      expect(exclude, isTrue);
      await app.stop(tester);
    });

    testWidgets('sends nothing when cancelled', (tester) async {
      await start(tester);
      await _addShows(tester);
      await _selectTwo(tester);
      await tap(tester, button('Delete'));
      await tap(tester, find.text('I understand that 2 titles are deleted'));
      await tap(tester, button('Cancel'));

      expect(_shows().bulkDeletes, isEmpty);
      expect(find.text('2 selected'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('lists the series that were not deleted and keeps them '
        'selected', (tester) async {
      await start(tester);
      await _addShows(tester);
      _shows().writeFailure = const ServerError(statusCode: 500);
      await _selectTwo(tester);
      await tap(tester, button('Delete'));
      await tap(tester, find.text('I understand that 2 titles are deleted'));
      await tap(tester, button('Delete 2 titles'));

      expect(find.text('2 titles were not changed'), findsOneWidget);
      expect(find.text('Alpha Show (2021)\nGamma Show (2023)'), findsOneWidget);
      expect(_shows().bulkDeletes, hasLength(1));
      await tap(tester, button('Close'));
      expect(find.text('2 selected'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('says which series may not have been deleted and reads '
        'the library again', (tester) async {
      await start(tester);
      await _addShows(tester);
      _shows().writeFailure = const OutcomeUnknown();
      await _selectTwo(tester);
      await tap(tester, button('Delete'));
      await tap(tester, find.text('I understand that 2 titles are deleted'));
      final listed = _shows().listed;
      await tap(tester, button('Delete 2 titles'));

      expect(find.text('2 titles may not have been changed'), findsOneWidget);
      expect(_shows().bulkDeletes, hasLength(1));
      expect(_shows().listed, listed + 1);
      await app.stop(tester);
    });
  });

  group('a selection of series and of titles of a service without it', () {
    Future<void> run(
      WidgetTester tester,
      Future<void> Function(
        BuildContext context,
        WidgetRef ref,
        List<LibrarySource> sources,
        List<LibraryItem> items, {
        required VoidCallback onSending,
        required void Function(Set<ItemRef> accepted) onSent,
      })
      action,
    ) async {
      final scope = app.services.registry.scope!;
      final sources = [
        for (final name in ['Shows', 'Films'])
          LibrarySource(
            active: scope.instances.firstWhere((i) => i.instance.name == name),
            options: options,
          ),
      ];
      final items = [
        for (final name in ['Shows', 'Films']) ...libraries[name]!.items,
      ];
      final element = tester.element(find.byType(LibraryViewBody));
      unawaited(
        action(
          element,
          element as WidgetRef,
          sources,
          items,
          onSending: () {},
          onSent: (_) {},
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('names the titles that are not sent when renaming', (
      tester,
    ) async {
      await start(tester);
      await _addShows(tester);
      await addServer('Films', ['Delta', 'Echo'], first: 10);
      await run(
        tester,
        (context, ref, sources, items, {required onSending, required onSent}) =>
            renameSelection(
              context,
              ref,
              sources,
              items,
              stillWanted: () => true,
              onSending: onSending,
              onSent: onSent,
            ),
      );

      expect(find.text('Rename the files of 3 titles?'), findsOneWidget);
      expect(
        find.textContaining('2 items not supported by Films, not sent'),
        findsOneWidget,
      );
      await tap(tester, button('Rename the files of 3 titles'));

      expect(_shows().renames.single, hasLength(3));
      expect(find.textContaining('Films'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('says nothing was sent when no service can', (tester) async {
      await start(tester);
      await addServer('Films', ['Delta']);
      await openSelection(tester);
      final scope = app.services.registry.scope!;
      final films = LibrarySource(
        active: scope.instances.firstWhere((i) => i.instance.name == 'Films'),
        options: options,
      );
      final element = tester.element(find.byType(LibraryViewBody));
      unawaited(
        deleteSelection(
          element,
          element as WidgetRef,
          [films],
          libraries['Films']!.items,
          onSending: () {},
          onSent: (_) {},
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Nothing was sent'), findsOneWidget);
      expect(
        find.textContaining('1 item not supported by Films, not sent'),
        findsOneWidget,
      );
      await app.stop(tester);
    });
  });

  testWidgets('deleting titles of two services sends one request to each', (
    tester,
  ) async {
    await start(tester);
    final attic = await _addLibrary('Attic');
    final lounge = await _addLibrary('Lounge');
    await openSelection(tester);
    final scope = app.services.registry.scope!;
    final sources = [
      for (final name in ['Attic', 'Lounge'])
        LibrarySource(
          active: scope.instances.firstWhere((i) => i.instance.name == name),
          options: options,
        ),
    ];
    final element = tester.element(find.byType(LibraryViewBody));
    unawaited(
      deleteSelection(
        element,
        element as WidgetRef,
        sources,
        [...libraries['Attic']!.items, ...libraries['Lounge']!.items],
        onSending: () {},
        onSent: (_) {},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Delete 6 titles?'), findsOneWidget);
    expect(find.text('3 titles on Attic'), findsOneWidget);
    expect(find.text('3 titles on Lounge'), findsOneWidget);
    await tap(tester, find.text('I understand that 6 titles are deleted'));
    await tap(tester, button('Delete 6 titles'));

    expect(_shows('Attic').bulkDeletes.single.$1.map((r) => r.instanceId), {
      attic,
    });
    expect(_shows('Lounge').bulkDeletes.single.$1, hasLength(3));
    expect(_shows('Lounge').bulkDeletes.single.$1.first.instanceId, lounge);
    expect(
      find.textContaining('Attic accepted the deletion of 3 titles.'),
      findsOneWidget,
    );
    await app.stop(tester);
  });

  for (final (mode, brightness, trueBlack) in [
    ('light', Brightness.light, false),
    ('dark', Brightness.dark, false),
    ('true black', Brightness.dark, true),
  ]) {
    testWidgets('the bulk actions fit 200% text on 320 dp, $mode', (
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
      await _addShows(tester);
      final semantics = tester.ensureSemantics();

      Future<void> check() async {
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
      }

      await tester.longPress(find.text('Alpha Show'));
      await tester.pumpAndSettle();
      await check();

      await tap(tester, button('Monitoring'));
      await check();
      await tap(tester, find.text('Future episodes'));
      await tap(tester, button('Review changes'));
      await check();
      await tap(tester, button('Cancel').last);
      await tap(tester, button('Cancel').last);

      await tap(tester, button('Rename files'));
      await check();
      await tap(tester, button('Cancel'));

      await tap(tester, button('Delete'));
      await check();
      await tap(tester, find.text('Delete files'));
      await tap(tester, find.text('I understand that 1 title is deleted'));
      await check();
      await tap(tester, button('Cancel'));
      semantics.dispose();
      await app.stop(tester);
    });
  }
}

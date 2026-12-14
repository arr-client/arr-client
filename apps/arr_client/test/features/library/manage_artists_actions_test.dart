library;

import 'dart:async';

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
        commandsOf,
        enabled,
        libraries,
        module,
        openSelection,
        options,
        start,
        tap,
        ticked;

const _monitorsOne = 'Applying this option also monitors 1 unmonitored artist.';

const _long =
    'Aaron Extraordinarily Long Named Orchestra of the Southern Hemisphere';

class ArtistBulkLibrary extends ManagedLibrary implements LibraryBulk {
  ArtistBulkLibrary({super.serverOptions}) : super(itemKind: MediaKind.artist);

  @override
  List<MonitorOption> get bulkMonitorOptions => [
    MonitorOption(
      id: 'all',
      label: (_) => 'All albums',
      alsoMonitorsItem: true,
    ),
    MonitorOption(id: 'none', label: (_) => 'None'),
  ];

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

Artist _artist(
  String instance,
  int id,
  String title, {
  int files = 12,
  bool monitored = true,
}) => Artist(
  ref: ItemRef(instanceId: instance, kind: MediaKind.artist, remoteId: id),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: monitored,
  state: ItemState.downloaded,
  qualityProfileId: 1,
  path: '/music/$title',
  sizeOnDisk: 1 << 30,
  trackFileCount: files,
  trackCount: files,
);

Future<String> _addArtists(
  WidgetTester tester, {
  Set<int> unmonitored = const {3},
}) async {
  final library = libraries['Songs'] = ArtistBulkLibrary(
    serverOptions: options,
  );
  commandsOf['Songs'] = FakeCommands();
  final id = await app.add(module, 'Songs');
  library.items = [
    _artist(id, 1, 'Alpha Band'),
    _artist(id, 2, 'Beta Band', files: 0, monitored: !unmonitored.contains(2)),
    _artist(id, 3, _long, files: 30, monitored: !unmonitored.contains(3)),
  ];
  await openSelection(tester);
  return id;
}

ArtistBulkLibrary _songs() => libraries['Songs']! as ArtistBulkLibrary;

Future<void> _selectTwo(WidgetTester tester) async {
  await tester.longPress(find.text('Alpha Band'));
  await tester.pumpAndSettle();
  await tap(tester, find.text(_long));
}

ItemRef _ref(String id, int remoteId) =>
    ItemRef(instanceId: id, kind: MediaKind.artist, remoteId: remoteId);

void main() {
  testWidgets('the selection bar offers every bulk action for artists', (
    tester,
  ) async {
    await start(tester);
    await _addArtists(tester);
    await _selectTwo(tester);

    for (final label in ['Edit', 'Monitoring', 'Rename files', 'Delete']) {
      expect(button(label), findsOneWidget, reason: label);
      expect(enabled(tester, label), isTrue, reason: label);
    }
    await app.stop(tester);
  });

  group('monitoring of selected artists', () {
    testWidgets('offers the Lidarr choices and sends nothing before the '
        'confirmation', (tester) async {
      await start(tester);
      await _addArtists(tester);
      await _selectTwo(tester);

      await tap(tester, button('Monitoring'));

      expect(find.text('Set monitoring of 2 titles on Songs'), findsOneWidget);
      expect(find.text('All albums'), findsOneWidget);
      expect(find.text('None'), findsOneWidget);
      await tap(tester, find.text('All albums'));
      await tap(tester, button('Review changes'));

      expect(find.text('Set monitoring of 2 titles?'), findsOneWidget);
      expect(find.text('2 titles on Songs'), findsOneWidget);
      expect(_songs().monitorings, isEmpty);
      await app.stop(tester);
    });

    testWidgets('says before applying that an option also monitors the '
        'unmonitored artists and not for None', (tester) async {
      await start(tester);
      await _addArtists(tester);
      await _selectTwo(tester);
      await tap(tester, button('Monitoring'));
      expect(find.textContaining('also monitors'), findsNothing);

      await tap(tester, find.text('All albums'));
      expect(find.text(_monitorsOne), findsOneWidget);
      await tap(tester, button('Review changes'));
      expect(find.textContaining(_monitorsOne), findsNWidgets(2));
      expect(_songs().monitorings, isEmpty);
      await tap(tester, button('Cancel').last);

      await tap(tester, find.text('None'));
      expect(find.textContaining('also monitors'), findsNothing);
      await tap(tester, button('Review changes'));
      expect(find.textContaining('also monitors'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('counts every unmonitored artist and says nothing when all '
        'are monitored', (tester) async {
      await start(tester);
      await _addArtists(tester, unmonitored: {2, 3});
      await tester.longPress(find.text('Alpha Band'));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Beta Band'));
      await tap(tester, find.text(_long));
      await tap(tester, button('Monitoring'));
      await tap(tester, find.text('All albums'));
      expect(
        find.text('Applying this option also monitors 2 unmonitored artists.'),
        findsOneWidget,
      );
      await app.stop(tester);
    });

    testWidgets('says nothing when every selected artist is monitored', (
      tester,
    ) async {
      await start(tester);
      await _addArtists(tester);
      await tester.longPress(find.text('Alpha Band'));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Beta Band'));
      await tap(tester, button('Monitoring'));
      await tap(tester, find.text('All albums'));
      expect(find.textContaining('also monitors'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('sends one request with the option and the ids', (
      tester,
    ) async {
      await start(tester);
      final id = await _addArtists(tester);
      await _selectTwo(tester);
      await tap(tester, button('Monitoring'));
      await tap(tester, find.text('None'));
      await tap(tester, button('Review changes'));

      await tap(tester, button('Set monitoring of 2 titles'));

      final (refs, option) = _songs().monitorings.single;
      expect(refs, [_ref(id, 3), _ref(id, 1)]);
      expect(option, 'none');
      expect(
        find.text('Songs accepted the monitoring of 2 titles.'),
        findsOneWidget,
      );
      await app.stop(tester);
    });

    testWidgets('an unknown outcome reads the library again and is sent '
        'once', (tester) async {
      await start(tester);
      await _addArtists(tester);
      _songs().writeFailure = const OutcomeUnknown();
      await _selectTwo(tester);
      await tap(tester, button('Monitoring'));
      await tap(tester, find.text('All albums'));
      await tap(tester, button('Review changes'));
      final listed = _songs().listed;
      await tap(tester, button('Set monitoring of 2 titles'));

      expect(find.text('2 titles may not have been changed'), findsOneWidget);
      expect(_songs().monitorings, hasLength(1));
      expect(_songs().listed, listed + 1);
      await app.stop(tester);
    });
  });

  group('renaming the files of selected artists', () {
    testWidgets('asks first and sends one request with the ids', (
      tester,
    ) async {
      await start(tester);
      final id = await _addArtists(tester);
      await _selectTwo(tester);

      await tap(tester, button('Rename files'));

      expect(find.text('Rename the files of 2 titles?'), findsOneWidget);
      expect(find.textContaining('cannot be undone'), findsOneWidget);
      expect(_songs().renames, isEmpty);
      await tap(tester, button('Rename the files of 2 titles'));
      expect(_songs().renames.single, [_ref(id, 3), _ref(id, 1)]);
      await app.stop(tester);
    });

    testWidgets('sends once while the request is open', (tester) async {
      await start(tester);
      await _addArtists(tester);
      _songs().writeGate = Completer();
      await _selectTwo(tester);
      await tap(tester, button('Rename files'));
      await tester.tap(button('Rename the files of 2 titles'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(enabled(tester, 'Rename files'), isFalse);
      expect(enabled(tester, 'Delete'), isFalse);
      expect(_songs().renames, hasLength(1));
      _songs().writeGate!.complete();
      await tester.pumpAndSettle();
      expect(_songs().renames, hasLength(1));
      await app.stop(tester);
    });
  });

  group('deleting selected artists', () {
    testWidgets('counts the files and size and keeps every choice off', (
      tester,
    ) async {
      await start(tester);
      await _addArtists(tester);
      await _selectTwo(tester);

      await tap(tester, button('Delete'));

      expect(find.text('Delete 2 titles?'), findsOneWidget);
      expect(
        find.textContaining('2 titles, 42 files, 2.0 GiB on disk'),
        findsOneWidget,
      );
      expect(ticked(tester, 'Delete files'), isFalse);
      expect(ticked(tester, 'Add import list exclusion'), isFalse);
      expect(enabled(tester, 'Delete 2 titles'), isFalse);
      expect(_songs().bulkDeletes, isEmpty);
      await app.stop(tester);
    });

    testWidgets('keeps the files by default and sends the ids', (tester) async {
      await start(tester);
      final id = await _addArtists(tester);
      await _selectTwo(tester);
      await tap(tester, button('Delete'));
      await tap(tester, find.text('I understand that 2 titles are deleted'));

      await tap(tester, button('Delete 2 titles'));

      final (refs, deleteFiles, exclude) = _songs().bulkDeletes.single;
      expect(refs, [_ref(id, 3), _ref(id, 1)]);
      expect(deleteFiles, isFalse);
      expect(exclude, isFalse);
      await app.stop(tester);
    });

    testWidgets('warns of the permanent loss and sends the choices', (
      tester,
    ) async {
      await start(tester);
      await _addArtists(tester);
      await _selectTwo(tester);
      await tap(tester, button('Delete'));

      await tap(tester, find.text('Delete files'));
      await tap(tester, find.text('Add import list exclusion'));

      expect(
        find.textContaining(
          'Permanent: 42 files (2.0 GiB) of these titles and their folders',
        ),
        findsOneWidget,
      );
      await tap(tester, find.text('I understand that 2 titles are deleted'));
      await tap(tester, button('Delete 2 titles'));

      final (_, deleteFiles, exclude) = _songs().bulkDeletes.single;
      expect(deleteFiles, isTrue);
      expect(exclude, isTrue);
      await app.stop(tester);
    });

    testWidgets('an unknown outcome reads the library again and never sends '
        'twice', (tester) async {
      await start(tester);
      await _addArtists(tester);
      _songs().writeFailure = const OutcomeUnknown();
      await _selectTwo(tester);
      await tap(tester, button('Delete'));
      await tap(tester, find.text('I understand that 2 titles are deleted'));
      final listed = _songs().listed;
      await tap(tester, button('Delete 2 titles'));

      expect(find.text('2 titles may not have been changed'), findsOneWidget);
      expect(_songs().bulkDeletes, hasLength(1));
      expect(_songs().listed, listed + 1);
      await app.stop(tester);
    });
  });

  for (final (mode, brightness, trueBlack) in [
    ('light', Brightness.light, false),
    ('dark', Brightness.dark, false),
    ('true black', Brightness.dark, true),
  ]) {
    testWidgets('the artist bulk actions fit 200% text on 320 dp, $mode', (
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
      await _addArtists(tester);
      final semantics = tester.ensureSemantics();

      Future<void> check() async {
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
      }

      await _selectTwo(tester);
      await check();

      await tap(tester, button('Monitoring'));
      await check();
      await tap(tester, find.text('None'));
      await tap(tester, button('Review changes'));
      await check();
      await tap(tester, button('Cancel').last);
      await tap(tester, find.text('All albums'));
      expect(find.text(_monitorsOne), findsOneWidget);
      await check();
      await tap(tester, button('Review changes'));
      expect(find.textContaining(_monitorsOne), findsNWidgets(2));
      await check();
      await tap(tester, button('Cancel').last);
      await tap(tester, button('Cancel').last);

      await tap(tester, button('Rename files'));
      await check();
      expectTextFits(find.textContaining(_long));
      await tap(tester, button('Cancel'));

      await tap(tester, button('Delete'));
      await check();
      expectTextFits(find.textContaining(_long));
      await tap(tester, find.text('Delete files'));
      await tap(tester, find.text('I understand that 2 titles are deleted'));
      await check();
      await tap(tester, button('Cancel'));
      semantics.dispose();
      await app.stop(tester);
    });
  }
}

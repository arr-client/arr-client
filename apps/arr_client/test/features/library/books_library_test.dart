library;

import 'package:arr_client/features/library/library_controller.dart';
import 'package:arr_client/features/library/library_details.dart';
import 'package:arr_client/features/library/library_request.dart';
import 'package:arr_client/features/library/manage/manage_calls.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../app/navigation_test.dart' show usePhone;
import '../../app/support.dart';
import 'library_screen_test.dart' show openLibrary, pumpSome, shown;
import 'manage_test.dart' show button, choose, enabled, tap, ticked;
import 'ordering_support.dart';

const _long =
    'Ursula Extraordinarily Long Named Storyteller of the Southern Isles';

const _options = [
  ServerOption(kind: ServerOptionKind.qualityProfile, id: 1, label: 'eBook'),
  ServerOption(
    kind: ServerOptionKind.metadataProfile,
    id: 1,
    label: 'Standard',
  ),
  ServerOption(kind: ServerOptionKind.metadataProfile, id: 2, label: 'Strict'),
];

const _authorFields = [
  'title',
  'lastName',
  'monitoredStatus',
  'qualityProfile',
  'metadataProfile',
  'nextBook',
  'lastBook',
  'added',
  'books',
  'bookProgress',
  'size',
  'rating',
  'path',
  'tags',
];

const _bookFields = [
  'title',
  'author',
  'releaseDate',
  'added',
  'rating',
  'size',
];

class _Authors extends ScriptedOrdering implements RenameGated, LibraryShelves {
  _Authors(this.books)
    : super(
        itemKind: MediaKind.author,
        serverOptions: _options,
        sorts: _authorFields,
        facetNames: const [facetGenre, facetMetadataProfile],
        quick: {
          'missing': {'Mary Alpha'},
          'continuing': {'Mary Alpha'},
          'ended': {_long},
        },
      );

  final ScriptedOrdering books;

  @override
  LibraryProvider get shelf => books;

  @override
  List<MonitorOption> get monitorOptions => bulkMonitorOptions;

  @override
  List<MonitorOption> get bulkMonitorOptions => [
    MonitorOption(id: 'missing', label: (_) => 'Missing books'),
    MonitorOption(id: 'none', label: (_) => 'None'),
  ];

  final monitorings = <(List<ItemRef>, String)>[];
  final renames = <List<ItemRef>>[];
  var renameChecks = 0;
  Result<void, ServiceFailure> deleting = const Ok(null);
  Result<void, ServiceFailure> renaming = const Ok(null);
  final bulkDeletes = <(List<ItemRef>, bool, bool)>[];
  final bulkEdits = <(List<ItemRef>, BulkEdit)>[];

  @override
  ServiceResult<void> bulkMonitoring(
    List<ItemRef> refs,
    String optionId,
  ) async {
    monitorings.add((refs, optionId));
    return const Ok(null);
  }

  @override
  ServiceResult<void> renamingAllowed() async {
    renameChecks++;
    return renaming;
  }

  @override
  ServiceResult<void> bulkRename(List<ItemRef> refs) async {
    renames.add(refs);
    return const Ok(null);
  }

  @override
  ServiceResult<void> bulkDelete(
    List<ItemRef> refs, {
    required bool deleteFiles,
    required bool addImportExclusion,
  }) async {
    bulkDeletes.add((refs, deleteFiles, addImportExclusion));
    return deleting;
  }

  @override
  ServiceResult<void> bulkEdit(List<ItemRef> refs, BulkEdit changes) async {
    bulkEdits.add((refs, changes));
    return const Ok(null);
  }
}

late _Authors _library;
late ScriptedOrdering _shelf;

class _Books extends FakeModule {
  _Books()
    : super(
        'books',
        offers: {CapabilityKind.library},
        itemKind: MediaKind.author,
        category: ModuleCategory.books,
        library: (context) => _library,
      );
}

Author _author(
  String instance,
  int id,
  String title, {
  int available = 1,
  int wanted = 4,
  int files = 1,
  SeriesStatus status = SeriesStatus.continuing,
  ItemState state = ItemState.partial,
}) => Author(
  ref: ItemRef(instanceId: instance, kind: MediaKind.author, remoteId: id),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: true,
  state: state,
  status: status,
  availableBookCount: available,
  bookCount: wanted,
  totalBookCount: wanted + 1,
  bookFileCount: files,
  qualityProfileId: 1,
  metadataProfileId: 1,
  sizeOnDisk: 1 << 30,
  path: '/books/$title',
);

Book _book(
  String instance,
  int id,
  String title, {
  int author = 1,
  String authorName = 'Mary Alpha',
  String? series,
  ItemState state = ItemState.downloaded,
}) => Book(
  ref: ItemRef(instanceId: instance, kind: MediaKind.book, remoteId: id),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: true,
  state: state,
  parent: ItemRef(
    instanceId: instance,
    kind: MediaKind.author,
    remoteId: author,
  ),
  parentTitle: authorName,
  seriesTitle: series,
  qualityProfileId: 1,
  releaseDate: DateTime.utc(1901, 1, id, 12),
  year: 1901,
  hasFile: state == ItemState.downloaded,
);

List<Author> _authors(String id) => [
  _author(id, 1, 'Mary Alpha'),
  _author(
    id,
    2,
    _long,
    available: 3,
    wanted: 3,
    files: 5,
    status: SeriesStatus.ended,
    state: ItemState.downloaded,
  ),
];

List<Book> _books(String id) => [
  _book(id, 1, 'First Light', series: 'Night Cycle #1'),
  _book(id, 2, 'Second Night', state: ItemState.missing),
  _book(id, 3, 'Ocean Floor', author: 2, authorName: _long),
];

Future<(TestApp, String)> _start(
  WidgetTester tester, {
  Size size = const Size(412, 900),
}) async {
  usePhone(tester, size);
  _shelf = ScriptedOrdering(
    itemKind: MediaKind.book,
    serverOptions: _options,
    sorts: _bookFields,
    facetNames: const [facetGenre],
    quick: {
      'missing': {'Second Night'},
      'wanted': {'Second Night'},
    },
    facts: {
      'author': {
        'First Light': const TextFact('b'),
        'Second Night': const TextFact('b'),
        'Ocean Floor': const TextFact('a'),
      },
    },
  );
  _library = _Authors(_shelf);
  final module = _Books();
  final app = await TestApp.start(tester, modules: [module]);
  final id = await app.add(module, 'Shelves');
  _library.items = _authors(id);
  _shelf.items = _books(id);
  return (app, id);
}

Future<void> _showBooks(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(ChoiceChip, 'Books'));
  await tester.pumpAndSettle();
  await pumpSome(tester);
}

Future<void> _openSort(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Sort'));
  await tester.pumpAndSettle();
}

Finder _sortItem(String label) =>
    find.widgetWithText(CheckedPopupMenuItem<LibrarySort>, label);

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

void main() {
  test('the progress of an author counts books on disk of books wanted', () {
    final progress = progressOf(_author('x', 1, 'A', files: 7))!;

    expect(progress.files, 1);
    expect(progress.episodes, 4);
    expect(progress.books, isTrue);
    expect(progress.state, ItemState.partial);
  });

  testWidgets('the books tab starts with the authors', (tester) async {
    final (app, _) = await _start(tester);
    await openLibrary(tester, app);

    expect(find.widgetWithText(ChoiceChip, 'Authors'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Books'), findsOneWidget);
    expect(find.text('Mary Alpha'), findsOneWidget);
    expect(find.text('Continuing'), findsWidgets);
    expect(find.text('Ended'), findsWidgets);
    expect(find.text('1/4'), findsOneWidget);
    expect(_shelf.listed, 0);
    await app.stop(tester);
  });

  testWidgets('the books show cover, author, series and state, and the choice '
      'is kept', (tester) async {
    final (app, _) = await _start(tester);
    await openLibrary(tester, app);

    await _showBooks(tester);

    expect(find.text('First Light'), findsOneWidget);
    expect(find.text('Night Cycle #1'), findsOneWidget);
    expect(find.text('Mary Alpha'), findsNWidgets(2));
    expect(find.text('Downloaded'), findsWidgets);
    expect(find.text('Missing'), findsWidgets);
    expect(find.byIcon(Icons.book_outlined), findsWidgets);
    expect(
      await app.services.preferences.booksSection(await app.activeProfile),
      MediaKind.book,
    );
    await app.stop(tester);
  });

  testWidgets('a book opens its own page and is not selected', (tester) async {
    final (app, _) = await _start(tester);
    final opened = <ItemRef>[];
    _library.route = (ref) {
      opened.add(ref);
      return ModuleRoute(
        instanceId: ref.instanceId,
        path: 'books/items/${ref.remoteId}',
      );
    };
    await openLibrary(tester, app);
    await _showBooks(tester);

    await tester.tap(find.text('First Light'));
    await tester.pumpAndSettle();

    expect(opened.last.kind, MediaKind.book);
    expect(opened.last.remoteId, 1);
    await app.stop(tester);
  });

  testWidgets('the books offer their own orders, by author among them', (
    tester,
  ) async {
    final (app, _) = await _start(tester);
    await openLibrary(tester, app);
    await _showBooks(tester);

    await _openSort(tester);
    for (final label in [
      'Title',
      'Author',
      'Release date',
      'Date added',
      'Rating',
      'Size on disk',
    ]) {
      expect(_sortItem(label), findsOneWidget, reason: label);
    }
    expect(_sortItem('First name'), findsNothing);
    await tester.tap(_sortItem('Author'));
    await tester.pumpAndSettle();

    expect(
      shown(tester, ['First Light', 'Second Night', 'Ocean Floor']).first,
      'Ocean Floor',
    );
    await app.stop(tester);
  });

  testWidgets('the authors offer the orders of the web index', (tester) async {
    final (app, _) = await _start(tester);
    await openLibrary(tester, app);

    await _openSort(tester);
    for (final label in [
      'First name',
      'Last name',
      'Monitored status',
      'Quality profile',
      'Metadata profile',
      'Next book',
      'Last book',
      'Date added',
      'Books',
      'Book progress',
      'Size on disk',
      'Rating',
      'Path',
      'Tags',
    ]) {
      await tester.ensureVisible(_sortItem(label));
      await tester.pumpAndSettle();
      expect(_sortItem(label), findsOneWidget, reason: label);
    }
    await app.stop(tester);
  });

  testWidgets('a request for books or authors opens that list', (tester) async {
    final (app, id) = await _start(tester);
    await openLibrary(tester, app);
    final container = _container(tester);

    container
        .read(libraryRequestProvider.notifier)
        .open(kind: MediaKind.book, instanceId: id);
    await tester.pumpAndSettle();
    await pumpSome(tester);
    expect(find.text('First Light'), findsOneWidget);

    container
        .read(libraryRequestProvider.notifier)
        .open(kind: MediaKind.author, instanceId: id);
    await tester.pumpAndSettle();
    await pumpSome(tester);
    expect(find.text('First Light'), findsNothing);
    expect(find.text('Mary Alpha'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('removing an author removes its books from the shelf', (
    tester,
  ) async {
    final (app, id) = await _start(tester);
    await openLibrary(tester, app);
    await _showBooks(tester);
    final container = _container(tester);

    await app.services.registry.scope!
        .instance(id)!
        .context
        .cache
        .remove(MediaKind.author, 1);
    await tester.pumpAndSettle();

    expect(find.text('First Light'), findsNothing);
    expect(find.text('Second Night'), findsNothing);
    expect(find.text('Ocean Floor'), findsOneWidget);
    final listed = _shelf.listed;
    _shelf.items = [_books(id).last];
    reloadLibrary(container, MediaKind.author, id);
    await pumpSome(tester);
    expect(_shelf.listed, listed + 1);
    expect(
      container.read(libraryProvider(MediaKind.book)).visible,
      hasLength(1),
    );
    await app.stop(tester);
  });

  group('selected authors', () {
    Future<void> select(WidgetTester tester) async {
      await tester.longPress(find.text('Mary Alpha'));
      await tester.pumpAndSettle();
      await tap(tester, find.text(_long));
    }

    testWidgets('are offered every bulk action', (tester) async {
      final (app, _) = await _start(tester);
      await openLibrary(tester, app);
      final books = find.widgetWithText(ChoiceChip, 'Books');
      expect(books, findsOneWidget);
      await select(tester);

      expect(books, findsNothing);
      for (final label in ['Edit', 'Monitoring', 'Rename files', 'Delete']) {
        expect(enabled(tester, label), isTrue, reason: label);
      }
      await app.stop(tester);
    });

    testWidgets('are monitored after the confirmation', (tester) async {
      final (app, _) = await _start(tester);
      await openLibrary(tester, app);
      await select(tester);

      await tap(tester, button('Monitoring'));
      await tap(tester, find.text('Missing books'));
      await tap(tester, button('Review changes'));
      expect(
        find.textContaining('which books of these authors'),
        findsOneWidget,
      );
      expect(_library.monitorings, isEmpty);
      await tap(tester, button('Set monitoring of 2 titles'));

      expect(_library.monitorings.single.$2, 'missing');
      expect(_library.monitorings.single.$1, hasLength(2));
      await app.stop(tester);
    });

    testWidgets('are renamed after being told what renaming does', (
      tester,
    ) async {
      final (app, _) = await _start(tester);
      await openLibrary(tester, app);
      await select(tester);

      await tap(tester, button('Rename files'));

      expect(_library.renameChecks, 1);
      expect(
        find.textContaining('moves them into the folders of that format'),
        findsOneWidget,
      );
      expect(_library.renames, isEmpty);
      await tap(tester, button('Rename the files of 2 titles'));

      expect(_library.renames.single, hasLength(2));
      await app.stop(tester);
    });

    testWidgets('are not renamed by a server that refuses it, which is told '
        'in place of the confirmation', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final (app, _) = await _start(tester, size: const Size(320, 900));
      await openLibrary(tester, app);
      _library.renaming = const Err(RenamingRefused());
      await select(tester);

      await tap(tester, button('Rename files'));

      expect(find.text('Nothing was sent'), findsOneWidget);
      expect(
        find.textContaining(
          'Shelves: Renaming files is turned off in the naming settings',
        ),
        findsOneWidget,
      );
      expect(button('Rename the files of 2 titles'), findsNothing);
      expect(_library.renames, isEmpty);
      expect(tester.takeException(), isNull);
      await tap(tester, button('Close'));
      expect(enabled(tester, 'Rename files'), isTrue);
      await app.stop(tester);
    });

    testWidgets('are deleted without files or exclusion unless asked', (
      tester,
    ) async {
      final (app, _) = await _start(tester);
      await openLibrary(tester, app);
      await select(tester);

      await tap(tester, button('Delete'));

      expect(find.textContaining('6 files, 2.0 GiB'), findsOneWidget);
      expect(ticked(tester, 'Delete files'), isFalse);
      expect(ticked(tester, 'Add import list exclusion'), isFalse);
      await tap(tester, find.text('I understand that 2 titles are deleted'));
      await tap(tester, button('Delete 2 titles'));

      final (_, files, exclude) = _library.bulkDeletes.single;
      expect(files, isFalse);
      expect(exclude, isFalse);
      await app.stop(tester);
    });

    testWidgets('that were only partly deleted say how far it got', (
      tester,
    ) async {
      final (app, _) = await _start(tester);
      await openLibrary(tester, app);
      await select(tester);
      _library.deleting = const Err(
        PartlyDeleted(deleted: 1, notSent: 0, cause: Forbidden()),
      );

      await tap(tester, button('Delete'));
      await tap(tester, find.text('I understand that 2 titles are deleted'));
      await tap(tester, button('Delete 2 titles'));

      expect(find.text('Not everything was deleted'), findsOneWidget);
      expect(
        find.textContaining('1 of 2 was deleted. The next deletion failed:'),
        findsOneWidget,
      );
      expect(
        find.textContaining('does not allow this account'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Nothing was left to send after it.'),
        findsOneWidget,
      );
      expect(find.textContaining('were not changed'), findsNothing);
      expect(find.text('Not confirmed as deleted:'), findsOneWidget);
      final dialog = find.byType(AlertDialog);
      expect(
        find.descendant(of: dialog, matching: find.text('Mary Alpha')),
        findsNothing,
      );
      expect(
        find.descendant(of: dialog, matching: find.text(_long)),
        findsOneWidget,
      );
      await app.stop(tester);
    });

    testWidgets('whose last deletion has an unknown outcome do not say it '
        'failed', (tester) async {
      final (app, _) = await _start(tester);
      await openLibrary(tester, app);
      await select(tester);
      _library.deleting = const Err(
        PartlyDeleted(deleted: 1, notSent: 0, cause: OutcomeUnknown()),
      );

      await tap(tester, button('Delete'));
      await tap(tester, find.text('I understand that 2 titles are deleted'));
      await tap(tester, button('Delete 2 titles'));

      expect(find.text('1 title may not have been changed'), findsOneWidget);
      expect(
        find.textContaining('The outcome of the next deletion is unknown:'),
        findsOneWidget,
      );
      expect(find.textContaining('The next deletion failed'), findsNothing);
      expect(find.text('Not everything was deleted'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('get a metadata profile and new book rule, and no path', (
      tester,
    ) async {
      final (app, _) = await _start(tester);
      await openLibrary(tester, app);
      await select(tester);

      await tap(tester, button('Edit'));
      expect(find.textContaining('Root folder'), findsNothing);
      await choose(tester, 'Metadata profile', 'Strict');
      expect(find.textContaining('remove books without files'), findsOneWidget);
      await choose(tester, 'Monitor new books', 'Only newer books');
      await tap(tester, button('Review changes'));
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining('remove books without files'),
        ),
        findsOneWidget,
      );

      expect(
        find.textContaining('Metadata profile is set to Strict.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Monitor new books is set to Only newer books.'),
        findsOneWidget,
      );
      expect(find.textContaining('remove books without files'), findsWidgets);
      expect(_library.bulkEdits, isEmpty);
      await tap(tester, button('Change 2 titles').last);

      final (_, change) = _library.bulkEdits.single;
      expect(change.metadataProfileId, 2);
      expect(change.monitorNewItems, MonitorNewItems.newOnes);
      expect(change.qualityProfileId, isNull);
      expect(change.monitored, isNull);
      await app.stop(tester);
    });
  });

  for (final (mode, brightness, trueBlack) in [
    ('light', Brightness.light, false),
    ('dark', Brightness.dark, false),
    ('true black', Brightness.dark, true),
  ]) {
    for (final layout in LibraryLayout.values) {
      testWidgets('authors and books fit 200% text on 320 dp in the '
          '${layout.name}, $mode', (tester) async {
        tester.platformDispatcher
          ..textScaleFactorTestValue = 2
          ..platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final (app, _) = await _start(tester, size: const Size(320, 900));
        if (trueBlack) {
          await app.services.preferences.setThemeMode(AppThemeMode.dark);
          await app.services.preferences.setTrueBlack(true);
        }
        for (final kind in [MediaKind.author, MediaKind.book]) {
          await app.services.preferences.saveView(
            await app.activeProfile,
            kind,
            LibraryView(layout: layout),
          );
        }
        final semantics = tester.ensureSemantics();
        await openLibrary(tester, app);
        await pumpSome(tester);

        expect(
          find.bySemanticsLabel(
            RegExp(r'Mary Alpha.*Author status: Continuing.*1 of 4 books'),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);

        await _showBooks(tester);

        expect(
          find.bySemanticsLabel(
            RegExp(r'First Light.*Mary Alpha.*Night Cycle #1'),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
        semantics.dispose();
        await app.stop(tester);
      });
    }
  }

  for (final (width, height, scale) in [
    (320.0, 568.0, 2.0),
    (320.0, 640.0, 2.0),
    (320.0, 568.0, 3.0),
    (320.0, 640.0, 3.0),
  ]) {
    testWidgets('authors can be selected and acted on at '
        '${width.toInt()}x${height.toInt()} and ${scale}x text', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final (app, _) = await _start(tester, size: Size(width, height));
      await openLibrary(tester, app);
      await pumpSome(tester);
      final list = find.byKey(const PageStorageKey('library author'));

      expect(tester.takeException(), isNull);
      expect(tester.getSize(list).height, greaterThan(80));
      await tap(tester, find.widgetWithText(ChoiceChip, 'Books'));
      await pumpSome(tester);
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(const PageStorageKey('library book'))).height,
        greaterThan(80),
      );
      await tap(tester, find.widgetWithText(ChoiceChip, 'Authors'));
      await pumpSome(tester);

      await tester.scrollUntilVisible(
        find.text('Mary Alpha'),
        60,
        scrollable: find
            .descendant(of: list, matching: find.byType(Scrollable))
            .first,
      );
      await tester.ensureVisible(find.text('Mary Alpha'));
      await tester.pumpAndSettle();
      await tester.longPress(find.text('Mary Alpha'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(tester.getSize(list).height, greaterThan(80));
      for (final label in ['Edit', 'Monitoring', 'Rename files', 'Delete']) {
        await tester.ensureVisible(button(label));
        await tester.pumpAndSettle();
        expect(button(label).hitTestable(), findsOneWidget, reason: label);
      }
      await tap(tester, button('Delete'));
      expect(tester.takeException(), isNull);
      expect(find.text('I understand that 1 title is deleted'), findsOneWidget);
      await app.stop(tester);
    });
  }

  testWidgets('authors that cannot be read leave the way to the books', (
    tester,
  ) async {
    final (app, _) = await _start(tester);
    _library.failure = const Unreachable();
    await openLibrary(tester, app);
    await pumpSome(tester);
    expect(find.text('Mary Alpha'), findsNothing);

    await _showBooks(tester);

    expect(find.text('First Light'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('a large shelf builds only the tiles in view', (tester) async {
    final (app, id) = await _start(tester);
    _shelf.items = [
      for (var i = 1; i <= 5000; i++)
        _book(id, i, 'Volume ${'$i'.padLeft(4, '0')}', series: 'Saga #$i'),
    ];
    await openLibrary(tester, app);
    await _showBooks(tester);

    expect(find.text('Volume 0001'), findsOneWidget);
    expect(find.textContaining('Volume ').evaluate().length, lessThan(40));
    expect(_shelf.listed, 1);
    await app.stop(tester);
  });
}

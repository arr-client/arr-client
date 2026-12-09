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

class MovieBulkLibrary extends ManagedLibrary implements LibraryBulk {
  MovieBulkLibrary({super.serverOptions}) : super(itemKind: MediaKind.movie);

  @override
  List<MonitorOption> get bulkMonitorOptions => [
    MonitorOption(
      id: 'monitored',
      label: (_) => 'Monitored',
      description: (_) => 'The server looks for these movies',
    ),
    MonitorOption(
      id: 'unmonitored',
      label: (_) => 'Not monitored',
      description: (_) => 'The server stops looking for these movies',
    ),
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

class GatedMovieLibrary extends MovieBulkLibrary implements RenameGated {
  GatedMovieLibrary({super.serverOptions});

  ServiceFailure? refusal;

  var asked = 0;

  Completer<void>? answerGate;

  @override
  ServiceResult<void> renamingAllowed() async {
    asked++;
    await answerGate?.future;
    final failure = refusal;
    return failure == null ? const Ok(null) : Err(failure);
  }
}

Future<GatedMovieLibrary> _addGated(
  WidgetTester tester, {
  ServiceFailure? refusal,
}) async {
  final library = GatedMovieLibrary(serverOptions: options)..refusal = refusal;
  libraries['Films'] = library;
  commandsOf['Films'] = FakeCommands();
  final id = await app.add(module, 'Films');
  library.items = [_film(id, 1, 'Alpha Film'), _film(id, 3, 'Gamma Film')];
  await openSelection(tester);
  return library;
}

Movie _film(String instance, int id, String title, {bool hasFile = true}) =>
    Movie(
      ref: ItemRef(instanceId: instance, kind: MediaKind.movie, remoteId: id),
      title: title,
      sortTitle: title.toLowerCase(),
      monitored: true,
      state: ItemState.downloaded,
      year: 2020 + id,
      qualityProfileId: 1,
      path: '/data/movies/$title',
      sizeOnDisk: hasFile ? 1 << 30 : 0,
      hasFile: hasFile,
    );

Future<String> _addFilms(WidgetTester tester) async {
  final library = libraries['Films'] = MovieBulkLibrary(serverOptions: options);
  commandsOf['Films'] = FakeCommands();
  final id = await app.add(module, 'Films');
  library.items = [
    _film(id, 1, 'Alpha Film'),
    _film(id, 2, 'Beta Film', hasFile: false),
    _film(id, 3, 'Gamma Film'),
  ];
  await openSelection(tester);
  return id;
}

MovieBulkLibrary _films() => libraries['Films']! as MovieBulkLibrary;

Future<void> _selectTwo(WidgetTester tester) async {
  await tester.longPress(find.text('Alpha Film'));
  await tester.pumpAndSettle();
  await tap(tester, find.text('Gamma Film'));
}

ItemRef _ref(String id, int remoteId) =>
    ItemRef(instanceId: id, kind: MediaKind.movie, remoteId: remoteId);

void main() {
  testWidgets('the selection bar offers every bulk action for movies', (
    tester,
  ) async {
    await start(tester);
    await _addFilms(tester);
    await _selectTwo(tester);

    for (final label in ['Edit', 'Monitoring', 'Rename files', 'Delete']) {
      expect(button(label), findsOneWidget, reason: label);
      expect(enabled(tester, label), isTrue, reason: label);
    }
    await app.stop(tester);
  });

  group('monitoring of selected movies', () {
    testWidgets('offers the movie choices in movie words and sends nothing '
        'before the confirmation', (tester) async {
      await start(tester);
      await _addFilms(tester);
      await _selectTwo(tester);

      await tap(tester, button('Monitoring'));

      expect(find.text('Set monitoring of 2 titles on Films'), findsOneWidget);
      expect(
        find.text('Choose whether the server monitors the selected titles.'),
        findsOneWidget,
      );
      expect(find.textContaining('season'), findsNothing);
      for (final text in [
        'Monitored',
        'The server looks for these movies',
        'Not monitored',
        'The server stops looking for these movies',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      await tap(tester, find.text('Not monitored'));
      await tap(tester, button('Review changes'));

      expect(find.text('Set monitoring of 2 titles?'), findsOneWidget);
      expect(find.text('2 titles on Films'), findsOneWidget);
      expect(
        find.textContaining('The server changes whether these titles are'),
        findsOneWidget,
      );
      expect(find.textContaining('episode'), findsNothing);
      expect(_films().monitorings, isEmpty);
      await app.stop(tester);
    });

    testWidgets('sends one request with the option and the ids', (
      tester,
    ) async {
      await start(tester);
      final id = await _addFilms(tester);
      await _selectTwo(tester);
      await tap(tester, button('Monitoring'));
      await tap(tester, find.text('Not monitored'));
      await tap(tester, button('Review changes'));

      await tap(tester, button('Set monitoring of 2 titles'));

      final (refs, option) = _films().monitorings.single;
      expect(refs, [_ref(id, 1), _ref(id, 3)]);
      expect(option, 'unmonitored');
      expect(
        find.text('Films accepted the monitoring of 2 titles.'),
        findsOneWidget,
      );
      expect(find.text('2 selected'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('says which movies may not have been changed', (tester) async {
      await start(tester);
      await _addFilms(tester);
      _films().writeFailure = const OutcomeUnknown();
      await _selectTwo(tester);
      await tap(tester, button('Monitoring'));
      await tap(tester, find.text('Monitored'));
      await tap(tester, button('Review changes'));
      final listed = _films().listed;
      await tap(tester, button('Set monitoring of 2 titles'));

      expect(find.text('2 titles may not have been changed'), findsOneWidget);
      expect(_films().monitorings, hasLength(1));
      expect(_films().listed, listed + 1);
      await app.stop(tester);
    });
  });

  group('renaming the files of selected movies', () {
    testWidgets('states that the server renames on disk and sends nothing '
        'yet', (tester) async {
      await start(tester);
      await _addFilms(tester);
      await _selectTwo(tester);

      await tap(tester, button('Rename files'));

      expect(find.text('Rename the files of 2 titles?'), findsOneWidget);
      expect(
        find.textContaining(
          'Films renames the files of these titles on its own disk',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('episode'), findsNothing);
      expect(
        find.textContaining('can move them between folders of the same title'),
        findsOneWidget,
      );
      expect(find.textContaining('cannot be undone'), findsOneWidget);
      expect(_films().renames, isEmpty);
      await app.stop(tester);
    });

    testWidgets('sends one request with the ids', (tester) async {
      await start(tester);
      final id = await _addFilms(tester);
      await _selectTwo(tester);
      await tap(tester, button('Rename files'));

      await tap(tester, button('Rename the files of 2 titles'));

      expect(_films().renames.single, [_ref(id, 1), _ref(id, 3)]);
      expect(
        find.textContaining('Films accepted the renaming of the files'),
        findsOneWidget,
      );
      await app.stop(tester);
    });

    testWidgets('sends once while the request is open', (tester) async {
      await start(tester);
      await _addFilms(tester);
      _films().writeGate = Completer();
      await _selectTwo(tester);
      await tap(tester, button('Rename files'));
      await tester.tap(button('Rename the files of 2 titles'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(enabled(tester, 'Rename files'), isFalse);
      expect(enabled(tester, 'Delete'), isFalse);
      expect(_films().renames, hasLength(1));
      _films().writeGate!.complete();
      await tester.pumpAndSettle();
      expect(_films().renames, hasLength(1));
      await app.stop(tester);
    });
  });

  group('renaming on a server that is asked first', () {
    testWidgets('with renaming off offers no confirmation, sends nothing and '
        'says why', (tester) async {
      await start(tester);
      final library = await _addGated(tester, refusal: const RenamingRefused());
      await _selectTwo(tester);

      await tap(tester, button('Rename files'));

      expect(find.text('Nothing was sent'), findsOneWidget);
      expect(
        find.textContaining('Films: Renaming files is turned off'),
        findsOneWidget,
      );
      expect(find.text('Rename the files of 2 titles?'), findsNothing);
      expect(library.asked, 1);
      expect(library.renames, isEmpty);
      await tap(tester, button('Close'));
      expect(enabled(tester, 'Rename files'), isTrue);
      await app.stop(tester);
    });

    testWidgets('with an unreadable setting sends nothing and says why', (
      tester,
    ) async {
      await start(tester);
      final library = await _addGated(
        tester,
        refusal: const RenamingRefused(unread: Unreachable()),
      );
      await _selectTwo(tester);

      await tap(tester, button('Rename files'));

      expect(
        find.textContaining(
          'The naming settings of this server could not be read',
        ),
        findsOneWidget,
      );
      expect(find.text('Rename the files of 2 titles?'), findsNothing);
      expect(library.renames, isEmpty);
      await app.stop(tester);
    });

    testWidgets('with renaming on confirms and sends once', (tester) async {
      await start(tester);
      final library = await _addGated(tester);
      await _selectTwo(tester);

      await tap(tester, button('Rename files'));
      expect(library.renames, isEmpty);
      await tap(tester, button('Rename the files of 2 titles'));

      expect(library.renames, hasLength(1));
      await app.stop(tester);
    });

    testWidgets('renames only on the servers that allow it and names the '
        'others', (tester) async {
      await start(tester);
      final on = GatedMovieLibrary(serverOptions: options);
      final off = GatedMovieLibrary(serverOptions: options)
        ..refusal = const RenamingRefused();
      final ids = <String, String>{};
      for (final (name, library, title) in [
        ('Films', on, 'Alpha Film'),
        ('Archive', off, 'Gamma Film'),
      ]) {
        libraries[name] = library;
        commandsOf[name] = FakeCommands();
        ids[name] = await app.add(module, name);
        library.items = [_film(ids[name]!, 1, title)];
      }
      await openSelection(tester);
      final scope = app.services.registry.scope!;
      final element = tester.element(find.byType(LibraryViewBody));
      unawaited(
        renameSelection(
          element,
          element as WidgetRef,
          [
            for (final instance in scope.instances)
              LibrarySource(active: instance, options: options),
          ],
          [...on.items, ...off.items],
          stillWanted: () => true,
          onSending: () {},
          onSent: (_) {},
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Archive: Renaming files is turned off'),
        findsOneWidget,
      );
      await tap(tester, button('Rename the files of 1 title'));
      expect(on.renames.single, [_ref(ids['Films']!, 1)]);
      expect(off.renames, isEmpty);
      await app.stop(tester);
    });

    testWidgets('holds the actions while it is asked', (tester) async {
      await start(tester);
      final library = await _addGated(tester);
      library.answerGate = Completer();
      await _selectTwo(tester);

      await tester.tap(button('Rename files'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(enabled(tester, 'Rename files'), isFalse);
      expect(find.byType(AlertDialog), findsNothing);
      library.answerGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Rename the files of 2 titles?'), findsOneWidget);
      expect(library.asked, 1);
      await app.stop(tester);
    });
  });

  group('a selection given up while the server is asked', () {
    Future<GatedMovieLibrary> askAndHold(
      WidgetTester tester, {
      ServiceFailure? refusal,
    }) async {
      await start(tester);
      final library = await _addGated(tester, refusal: refusal);
      library.answerGate = Completer();
      await _selectTwo(tester);
      await tester.tap(button('Rename files'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      return library;
    }

    Future<void> answer(WidgetTester tester, GatedMovieLibrary library) async {
      library.answerGate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(library.renames, isEmpty);
    }

    testWidgets('gets no confirmation once cancelled', (tester) async {
      final library = await askAndHold(tester);

      await tap(tester, find.byTooltip('Cancel selection'));
      await answer(tester, library);

      expect(find.text('2 selected'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('gets no refusal either once cancelled', (tester) async {
      final library = await askAndHold(
        tester,
        refusal: const RenamingRefused(),
      );

      await tap(tester, find.byTooltip('Cancel selection'));
      await answer(tester, library);

      await app.stop(tester);
    });

    testWidgets('gets no confirmation once changed, and can ask again', (
      tester,
    ) async {
      final library = await askAndHold(tester);

      await tap(tester, find.text('Gamma Film'));
      await answer(tester, library);

      expect(find.text('1 selected'), findsOneWidget);
      expect(enabled(tester, 'Rename files'), isTrue);
      await tap(tester, button('Rename files'));
      expect(find.text('Rename the files of 1 title?'), findsOneWidget);
      await app.stop(tester);
    });
  });

  group('deleting selected movies', () {
    testWidgets('counts the files of movies that have one, in movie words, '
        'with every choice off', (tester) async {
      await start(tester);
      await _addFilms(tester);
      await _selectTwo(tester);

      await tap(tester, button('Delete'));

      expect(find.text('Delete 2 titles?'), findsOneWidget);
      expect(find.text('2 titles on Films'), findsOneWidget);
      expect(
        find.textContaining('2 titles, 2 files, 2.0 GiB on disk'),
        findsOneWidget,
      );
      expect(find.textContaining('episode'), findsNothing);
      expect(ticked(tester, 'Delete files'), isFalse);
      expect(ticked(tester, 'Add import list exclusion'), isFalse);
      expect(enabled(tester, 'Delete 2 titles'), isFalse);
      expect(_films().bulkDeletes, isEmpty);
      await app.stop(tester);
    });

    testWidgets('counts a movie without a file as no file', (tester) async {
      await start(tester);
      await _addFilms(tester);
      await tester.longPress(find.text('Beta Film'));
      await tester.pumpAndSettle();

      await tap(tester, button('Delete'));

      expect(
        find.textContaining('1 title, no files, 0 B on disk'),
        findsOneWidget,
      );
      await app.stop(tester);
    });

    testWidgets('needs the acknowledgement before it can be confirmed', (
      tester,
    ) async {
      await start(tester);
      await _addFilms(tester);
      await _selectTwo(tester);
      await tap(tester, button('Delete'));

      await tap(tester, find.text('I understand that 2 titles are deleted'));
      expect(enabled(tester, 'Delete 2 titles'), isTrue);
      await tap(tester, find.text('I understand that 2 titles are deleted'));
      expect(enabled(tester, 'Delete 2 titles'), isFalse);
      await app.stop(tester);
    });

    testWidgets('keeps the files by default and sends the ids', (tester) async {
      await start(tester);
      final id = await _addFilms(tester);
      await _selectTwo(tester);
      await tap(tester, button('Delete'));
      await tap(tester, find.text('I understand that 2 titles are deleted'));

      await tap(tester, button('Delete 2 titles'));

      final (refs, deleteFiles, exclude) = _films().bulkDeletes.single;
      expect(refs, [_ref(id, 1), _ref(id, 3)]);
      expect(deleteFiles, isFalse);
      expect(exclude, isFalse);
      expect(
        find.text('Films accepted the deletion of 2 titles.'),
        findsOneWidget,
      );
      await app.stop(tester);
    });

    testWidgets('warns of the permanent loss of files and sends the '
        'choices', (tester) async {
      await start(tester);
      await _addFilms(tester);
      await _selectTwo(tester);
      await tap(tester, button('Delete'));

      await tap(tester, find.text('Delete files'));
      await tap(tester, find.text('Add import list exclusion'));

      expect(
        find.textContaining(
          'Permanent: 2 files (2.0 GiB) of these titles and their folders '
          "are deleted from the server's disk.",
        ),
        findsOneWidget,
      );
      await tap(tester, find.text('I understand that 2 titles are deleted'));
      await tap(tester, button('Delete 2 titles'));

      final (_, deleteFiles, exclude) = _films().bulkDeletes.single;
      expect(deleteFiles, isTrue);
      expect(exclude, isTrue);
      await app.stop(tester);
    });

    testWidgets('sends nothing when cancelled and keeps the selection', (
      tester,
    ) async {
      await start(tester);
      await _addFilms(tester);
      await _selectTwo(tester);
      await tap(tester, button('Delete'));
      await tap(tester, find.text('I understand that 2 titles are deleted'));
      await tap(tester, button('Cancel'));

      expect(_films().bulkDeletes, isEmpty);
      expect(find.text('2 selected'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('lists the movies not deleted and keeps them selected', (
      tester,
    ) async {
      await start(tester);
      await _addFilms(tester);
      _films().writeFailure = const ServerError(statusCode: 500);
      await _selectTwo(tester);
      await tap(tester, button('Delete'));
      await tap(tester, find.text('I understand that 2 titles are deleted'));
      await tap(tester, button('Delete 2 titles'));

      expect(find.text('2 titles were not changed'), findsOneWidget);
      expect(_films().bulkDeletes, hasLength(1));
      await tap(tester, button('Close'));
      expect(find.text('2 selected'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('says which movies may not have been deleted, reads the '
        'library again and never sends twice', (tester) async {
      await start(tester);
      await _addFilms(tester);
      _films().writeFailure = const OutcomeUnknown();
      await _selectTwo(tester);
      await tap(tester, button('Delete'));
      await tap(tester, find.text('I understand that 2 titles are deleted'));
      final listed = _films().listed;
      await tap(tester, button('Delete 2 titles'));

      expect(find.text('2 titles may not have been changed'), findsOneWidget);
      expect(_films().bulkDeletes, hasLength(1));
      expect(_films().listed, listed + 1);
      await app.stop(tester);
    });
  });

  for (final (mode, brightness, trueBlack) in [
    ('light', Brightness.light, false),
    ('dark', Brightness.dark, false),
    ('true black', Brightness.dark, true),
  ]) {
    testWidgets('the movie bulk actions fit 200% text on 320 dp, $mode', (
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
      await _addFilms(tester);
      final semantics = tester.ensureSemantics();

      Future<void> check() async {
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
      }

      await tester.longPress(find.text('Alpha Film'));
      await tester.pumpAndSettle();
      await check();

      await tap(tester, button('Monitoring'));
      await check();
      await tap(tester, find.text('Not monitored'));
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

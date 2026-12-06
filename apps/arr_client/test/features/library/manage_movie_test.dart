library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'manage_test.dart'
    show
        ManagedLibrary,
        app,
        button,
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

const _folder = '/data/movies/Example Film (2020)';

Movie _movie(
  String instance, {
  String? path = _folder,
  bool hasFile = true,
  int size = 3 << 30,
}) => Movie(
  ref: ItemRef(instanceId: instance, kind: MediaKind.movie, remoteId: 1),
  title: 'Example Film',
  sortTitle: 'example film',
  monitored: true,
  state: hasFile ? ItemState.downloaded : ItemState.missing,
  year: 2020,
  qualityProfileId: 1,
  path: path,
  sizeOnDisk: size,
  file: hasFile
      ? MediaFile(id: 4, path: '$_folder/Example Film.mkv', size: size)
      : null,
);

Future<String> _addMovie(
  WidgetTester tester, {
  String? path = _folder,
  bool hasFile = true,
  int size = 3 << 30,
}) async {
  libraries.clear();
  commandsOf.clear();
  final library = libraries['Films'] = ManagedLibrary(serverOptions: options);
  commandsOf['Films'] = FakeCommands();
  final id = await app.add(module, 'Films');
  library.items = [_movie(id, path: path, hasFile: hasFile, size: size)];
  await app.pump(tester);
  return id;
}

ItemRef _ref(String id) =>
    ItemRef(instanceId: id, kind: MediaKind.movie, remoteId: 1);

Future<(String, bool Function())> _openDelete(
  WidgetTester tester, {
  String? path = _folder,
  bool hasFile = true,
  int size = 3 << 30,
}) async {
  final id = await _addMovie(tester, path: path, hasFile: hasFile, size: size);
  var closed = false;
  navigatorOf(id).openDelete(_ref(id)).then((_) => closed = true).ignore();
  await tester.pumpAndSettle();
  return (id, () => closed);
}

void main() {
  group('deleting a movie', () {
    testWidgets('names it, its folder, file count and size, all off', (
      tester,
    ) async {
      await start(tester);
      final (_, closed) = await _openDelete(tester);

      expect(find.text('Delete movie?'), findsOneWidget);
      expect(find.text('Example Film (2020)'), findsOneWidget);
      expect(find.text('Folder: $_folder'), findsOneWidget);
      expect(find.text('1 movie file, 3.0 GiB'), findsOneWidget);
      expect(ticked(tester, 'Delete files'), isFalse);
      expect(ticked(tester, 'Add import list exclusion'), isFalse);
      expect(
        find.text("The movie file and the folder stay on the server's disk."),
        findsOneWidget,
      );
      expect(find.text('Import lists may add it again.'), findsOneWidget);

      await tap(tester, button('Cancel'));
      expect(closed(), isTrue);
      expect(libraries['Films']!.deletes, isEmpty);
      await app.stop(tester);
    });

    testWidgets('says in words what deleting the files takes', (tester) async {
      await start(tester);
      final (id, _) = await _openDelete(tester);

      await tap(tester, find.text('Delete files'));

      expect(
        find.text(
          'Permanent: 1 movie file (3.0 GiB) of Example Film (2020) and '
          'the folder $_folder are deleted from the server\'s disk. This '
          'cannot be undone.',
        ),
        findsOneWidget,
      );
      expect(ticked(tester, 'Add import list exclusion'), isFalse);
      await tap(tester, find.text('Add import list exclusion'));
      expect(find.text('Import lists will not add it again.'), findsOneWidget);
      await tap(tester, button('Delete movie'));

      expect(libraries['Films']!.deletes, [(_ref(id), true, true)]);
      await app.stop(tester);
    });

    testWidgets('says no movie file when there is none', (tester) async {
      await start(tester);
      await _openDelete(tester, hasFile: false, size: 0);

      expect(find.text('No movie file, 0 B'), findsOneWidget);
      await tap(tester, find.text('Delete files'));
      expect(
        find.textContaining('Permanent: no movie file (0 B)'),
        findsOneWidget,
      );
      await app.stop(tester);
    });

    testWidgets('keeps the size alone when the folder is not known', (
      tester,
    ) async {
      await start(tester);
      await _openDelete(tester, path: null);

      expect(find.textContaining('Folder:'), findsNothing);
      expect(find.text('3.0 GiB on disk'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('sends files and exclusion off unless chosen', (tester) async {
      await start(tester);
      final (id, closed) = await _openDelete(tester);

      await tap(tester, button('Delete movie'));

      expect(libraries['Films']!.deletes, [(_ref(id), false, false)]);
      expect(closed(), isTrue);
      await app.stop(tester);
    });

    testWidgets('is marked busy before the answer and sent once', (
      tester,
    ) async {
      await start(tester);
      final (_, closed) = await _openDelete(tester);
      final library = libraries['Films']!..writeGate = Completer();

      await tester.tap(button('Delete movie'));
      await tester.pump();
      expect(enabled(tester, 'Cancel'), isFalse);
      await tester.tap(button('Delete movie'), warnIfMissed: false);
      await pumpSome(tester);

      expect(library.deletes, hasLength(1));
      expect(closed(), isFalse);
      library.writeGate!.complete();
      await tester.pumpAndSettle();
      expect(library.deletes, hasLength(1));
      expect(closed(), isTrue);
      await app.stop(tester);
    });

    testWidgets('shows what the server says and is never sent again', (
      tester,
    ) async {
      await start(tester);
      final (_, closed) = await _openDelete(tester);
      libraries['Films']!.writeFailure = const Validation(['Path is in use']);

      await tap(tester, button('Delete movie'));

      expect(find.textContaining('Path is in use'), findsOneWidget);
      expect(find.text('Delete movie'), findsNothing);
      expect(libraries['Films']!.deletes, hasLength(1));
      expect(closed(), isFalse);
      await tap(tester, button('Close'));
      expect(closed(), isTrue);
      expect(libraries['Films']!.deletes, hasLength(1));
      await app.stop(tester);
    });
  });

  for (final (mode, brightness, trueBlack) in [
    ('light', Brightness.light, false),
    ('dark', Brightness.dark, false),
    ('true black', Brightness.dark, true),
  ]) {
    testWidgets('delete of a movie fits 200% text on 320 dp, $mode', (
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
      final id = await _addMovie(tester);
      final semantics = tester.ensureSemantics();

      Future<void> check() async {
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
      }

      navigatorOf(id).openDelete(_ref(id)).ignore();
      await tester.pumpAndSettle();
      await check();
      await tap(tester, find.text('Delete files'));
      await tap(tester, find.text('Add import list exclusion'));
      await check();
      await tap(tester, button('Cancel'));
      semantics.dispose();
      await app.stop(tester);
    });
  }
}

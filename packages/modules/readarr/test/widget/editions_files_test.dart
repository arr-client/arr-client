import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _longName =
    'A.Very.Long.File.Name.That.Never.Breaks.Anywhere.At.All.Because.It.Is.'
    'One.Single.Word.Of.Dots.mp3';

final int _authorId = records('bookfile_audio').first['authorId']! as int;

final _bookScreen = const ModuleRoute(
  instanceId: instanceId,
  path: 'readarr/books/15',
);

final _authorScreen = ModuleRoute(
  instanceId: instanceId,
  path: 'readarr/authors/$_authorId',
);

FakeReadarr _server() {
  final server = FakeReadarr()
    ..holdAudioBooks()
    ..renamePreview = records('rename_preview_author')
    ..retagPreview = records('retag_preview_author')
    ..command = record('command_rename_files');
  server.editions[15] = [
    for (final edition in server.editions[15]!)
      switch (edition['id']) {
        23 => {...edition, 'publisher': 'Example Press', 'format': 'Audio CD'},
        _ => edition,
      },
  ];
  return server;
}

void _status(FakeReadarr server, Map<String, Object?> change) =>
    server.overrides['system/status'] = FakeReadarr.body(
      jsonEncode({...record('system_status'), ...change}),
    );

void main() {
  late FakeReadarr server;
  late Screens screens;

  setUp(() {
    server = _server();
    screens = Screens(server: server);
  });

  Future<void> open(
    WidgetTester tester,
    ModuleRoute route, {
    Size size = const Size(400, 4000),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await screens.open(tester, route, textScale: textScale);
  }

  Future<void> step(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await step(tester);
  }

  Future<void> menu(WidgetTester tester, String entry) async {
    await tap(tester, find.byTooltip('More actions'));
    await tap(tester, find.text(entry));
    await tester.pumpAndSettle();
  }

  Finder inDialog(Finder finder) =>
      find.descendant(of: find.byType(AlertDialog), matching: finder);

  Finder button(String label) =>
      find.ancestor(of: find.text(label), matching: find.byType(FilledButton));

  bool enabled(WidgetTester tester, String label) =>
      tester.widget<FilledButton>(button(label)).onPressed != null;

  Future<void> openEditions(WidgetTester tester) async {
    await open(tester, _bookScreen);
    await tap(tester, find.text('Change edition'));
    await tester.pumpAndSettle();
  }

  SwitchListTile switching(WidgetTester tester) => tester.widget(
    find.widgetWithText(SwitchListTile, 'Let the server switch editions'),
  );

  testWidgets('the editions of a book name what tells them apart', (
    tester,
  ) async {
    await open(tester, _bookScreen);

    expect(find.textContaining('Audio CD · eng · Example Press'), findsOne);
    expect(find.textContaining('305 pages'), findsOne);
    expect(find.textContaining('ISBN 9780553448122'), findsOne);
    expect(find.textContaining('ASIN '), findsWidgets);
  });

  group('changing the edition', () {
    for (final held in [true, false]) {
      testWidgets('the switch starts as the server has it: $held', (
        tester,
      ) async {
        byId(server.books, 15)['anyEditionOk'] = held;

        await openEditions(tester);

        expect(switching(tester).value, held);
        expect(enabled(tester, 'Review change'), isFalse);
        expect(server.writes, isEmpty);
      });
    }

    for (final (name, status, said) in [
      (
        'Readarr',
        {'version': '0.4.18.2805'},
        'stay on the edition they were imported as',
      ),
      (
        'Bookshelf',
        {'version': '0.4.21.182', 'packageAuthor': 'pennydreadful'},
        'puts every file of this book on that edition',
      ),
      (
        'an unknown server',
        {'version': '0.5.0.1'},
        'The app cannot tell what this server does',
      ),
    ]) {
      testWidgets('is confirmed with what $name does to files', (tester) async {
        _status(server, status);
        await openEditions(tester);
        await tap(tester, find.text('Edition 23'));
        await tap(tester, button('Review change'));
        await tester.pumpAndSettle();

        expect(inDialog(find.textContaining('Edition 23')), findsOne);
        expect(inDialog(find.textContaining(said)), findsOne);
        expect(server.writes, isEmpty);

        await tap(tester, inDialog(find.text('Change edition')));
        await tester.pumpAndSettle();

        expect(server.writes.single.path, 'api/v1/book/15');
        expect(find.text('The edition was changed'), findsOne);
      });
    }

    testWidgets('sends nothing when the confirmation is left', (tester) async {
      await openEditions(tester);
      await tap(tester, find.text('Edition 23'));
      await tap(tester, button('Review change'));
      await tester.pumpAndSettle();
      await tap(tester, inDialog(find.text('Cancel')));
      await tester.pumpAndSettle();

      expect(server.writes, isEmpty);
    });

    testWidgets('can change the switch alone', (tester) async {
      await openEditions(tester);
      await tap(tester, find.byType(SwitchListTile));
      await tap(tester, button('Review change'));
      await tester.pumpAndSettle();
      expect(inDialog(find.textContaining('told to keep')), findsOne);
      await tap(tester, inDialog(find.text('Change edition')));
      await tester.pumpAndSettle();

      final sent = sentBody(server.writes.single)! as Map<String, Object?>;
      expect(sent['anyEditionOk'], isFalse);
    });

    testWidgets('says why nothing was sent during the first scan', (
      tester,
    ) async {
      byId(server.authors, _authorId)
        ..['addOptions'] = <String, Object?>{}
        ..['authorName'] = 'Example Author';
      server.commands = [
        {
          'name': 'RefreshAuthor',
          'status': 'started',
          'body': {'authorId': _authorId},
        },
      ];
      await openEditions(tester);
      await tap(tester, find.text('Edition 23'));
      await tap(tester, button('Review change'));
      await tester.pumpAndSettle();
      await tap(tester, inDialog(find.text('Change edition')));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('still scanning Example Author'),
        findsWidgets,
      );
      expect(server.writes, isEmpty);
    });

    testWidgets('sends nothing when the book changed meanwhile', (
      tester,
    ) async {
      await openEditions(tester);
      await tap(tester, find.text('Edition 23'));
      await tap(tester, button('Review change'));
      await tester.pumpAndSettle();
      byId(server.books, 15)['anyEditionOk'] = false;
      await tap(tester, inDialog(find.text('Change edition')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Nothing was changed: the book'), findsOne);
      expect(server.writes, isEmpty);
    });
  });

  group('changing the quality of a file', () {
    Future<void> toDialog(WidgetTester tester) async {
      await open(tester, _bookScreen);
      await tap(tester, find.byTooltip('Change the quality of 1.mp3'));
      await tester.pumpAndSettle();
      expect(find.text('Recorded now: M4B'), findsOne);
      expect(enabled(tester, 'Review change'), isFalse);
      await tap(tester, find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tap(tester, find.text('MP3').last);
      await tester.pumpAndSettle();
      await tap(tester, button('Review change'));
      await tester.pumpAndSettle();
    }

    testWidgets('is confirmed with the file named', (tester) async {
      await toDialog(tester);

      expect(inDialog(find.text('/redacted/1.mp3')), findsOne);
      expect(inDialog(find.textContaining('1.mp3 as MP3')), findsOne);
      expect(server.writes, isEmpty);

      await tap(tester, inDialog(find.text('Change quality')));
      await tester.pumpAndSettle();

      expect(server.writes.single.path, 'api/v1/bookfile/editor');
      expect(find.text('The quality was changed'), findsOne);
    });

    testWidgets('sends nothing when the confirmation is left', (tester) async {
      await toDialog(tester);
      await tap(tester, inDialog(find.text('Cancel')));
      await tester.pumpAndSettle();

      expect(server.writes, isEmpty);
    });

    testWidgets('sends nothing when the file changed meanwhile', (
      tester,
    ) async {
      await toDialog(tester);
      server.bookFiles.removeWhere((file) => file['id'] == 3);
      await tap(tester, inDialog(find.text('Change quality')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Nothing was changed: the file'), findsOne);
      expect(server.writes, isEmpty);
    });
  });

  for (final (screen, route) in [
    ('book', _bookScreen),
    ('author', _authorScreen),
  ]) {
    testWidgets('the $screen screen offers both previews', (tester) async {
      await open(tester, route);
      await tap(tester, find.byTooltip('More actions'));

      expect(find.text('Preview rename'), findsOne);
      expect(find.text('Preview retag'), findsOne);
    });
  }

  group('renaming and retagging', () {
    testWidgets('only the ticked files are renamed, and followed to the end', (
      tester,
    ) async {
      await open(tester, _authorScreen);
      await menu(tester, 'Preview rename');

      expect(find.text('2 files selected'), findsOne);
      expect(find.text('Audio book 15'), findsWidgets);
      await tap(tester, find.byType(Checkbox).last);
      await tap(tester, find.text('Rename 1 file'));
      await tester.pumpAndSettle();
      expect(inDialog(find.textContaining('/redacted/1.mp3')), findsOne);
      expect(inDialog(find.textContaining('cannot undo')), findsOne);
      expect(server.writes, isEmpty);

      await tap(tester, inDialog(find.text('Rename')));

      expect(sentBody(server.writes.single), {
        'name': 'RenameFiles',
        'authorId': _authorId,
        'files': [3],
      });
      expect(find.text('Renaming files is waiting on the server'), findsOne);

      server
        ..command = {
          ...record('command_rename_files'),
          'status': 'completed',
          'result': 'successful',
        }
        ..renamePreview = records('rename_preview_empty');
      await tester.pump(CommandFollower.pollEvery);
      await tester.pumpAndSettle();

      expect(find.text('Files renamed'), findsOne);
      expect(find.text('The server has nothing to rename here.'), findsOne);
      expect(server.writes, hasLength(1));
    });

    testWidgets('a retag says the files are rewritten', (tester) async {
      server.command = record('command_retag_files');
      await open(tester, _bookScreen);
      await menu(tester, 'Preview retag');
      await tap(tester, find.text('Retag 3 files'));
      await tester.pumpAndSettle();

      expect(
        inDialog(find.textContaining('The server rewrites 3 files')),
        findsOne,
      );
      await tap(tester, inDialog(find.text('Cancel')));
      await tester.pumpAndSettle();
      expect(server.writes, isEmpty);
    });

    for (final (name, change, warning)
        in <(String, void Function(FakeReadarr), String?)>[
          ('off', (server) {}, null),
          (
            'on',
            (server) => server.metadataProvider = record(
              'config_metadataprovider_scrub',
            ),
            'Tag scrubbing is on at the server: all other tags',
          ),
          (
            'unreadable',
            (server) => server.overrides['config/metadataprovider'] =
                FakeReadarr.body('', status: 500),
            'could not read whether the server scrubs tags',
          ),
        ]) {
      testWidgets('the retag confirmation with scrubbing $name', (
        tester,
      ) async {
        change(server);
        await open(tester, _bookScreen);
        await menu(tester, 'Preview retag');
        await tap(tester, find.text('Retag 3 files'));
        await tester.pumpAndSettle();

        expect(
          inDialog(find.textContaining('erased')),
          warning == null ? findsNothing : findsOne,
        );
        if (warning != null) {
          expect(inDialog(find.textContaining(warning)), findsOne);
        }
        expect(server.writes, isEmpty);
      });
    }

    testWidgets('nothing is retagged when scrubbing is turned on meanwhile', (
      tester,
    ) async {
      await open(tester, _bookScreen);
      await menu(tester, 'Preview retag');
      await tap(tester, find.text('Retag 3 files'));
      await tester.pumpAndSettle();
      server.metadataProvider = record('config_metadataprovider_scrub');
      await tap(tester, inDialog(find.text('Retag')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Nothing was retagged'), findsOne);
      expect(server.writes, isEmpty);
    });

    for (final (name, change, reason)
        in <(String, void Function(FakeReadarr), String)>[
          (
            'in Calibre',
            (server) => server.rootFolders.first['isCalibreLibrary'] = true,
            'Calibre manages this file',
          ),
          (
            'not checked',
            (server) => server.overrides['rootfolder'] = FakeReadarr.body(
              '',
              status: 500,
            ),
            'could not check that Calibre does not manage this file',
          ),
        ]) {
      testWidgets('no retag is offered for files $name', (tester) async {
        change(server);
        await open(tester, _bookScreen);
        await menu(tester, 'Preview retag');

        expect(find.textContaining(reason), findsNWidgets(3));
        expect(find.byType(Checkbox), findsNothing);
        expect(find.textContaining('Retag 3'), findsNothing);
        expect(find.byType(FilledButton), findsNothing);
        expect(server.writes, isEmpty);
      });
    }

    testWidgets('only the files outside Calibre are retagged', (tester) async {
      server.command = record('command_retag_files');
      server.rootFolders.add({'path': '/calibre', 'isCalibreLibrary': true});
      server.retagPreview = [
        server.retagPreview.first,
        {...server.retagPreview.last, 'path': '/calibre/Book.epub'},
      ];
      await open(tester, _authorScreen);
      await menu(tester, 'Preview retag');

      expect(find.byType(Checkbox), findsOne);
      expect(find.textContaining('Calibre manages this file'), findsOne);
      await tap(tester, find.text('Retag 1 file'));
      await tester.pumpAndSettle();
      expect(inDialog(find.textContaining('Book.epub')), findsNothing);
      await tap(tester, inDialog(find.text('Retag')));

      expect(sentBody(server.writes.single), {
        'name': 'RetagFiles',
        'authorId': _authorId,
        'files': [3],
      });
    });

    testWidgets('nothing is sent when the preview changed', (tester) async {
      await open(tester, _authorScreen);
      await menu(tester, 'Preview rename');
      await tap(tester, find.text('Rename 2 files'));
      await tester.pumpAndSettle();
      server.renamePreview = [
        {...server.renamePreview.first, 'newPath': '/elsewhere.mp3'},
        server.renamePreview.last,
      ];
      await tap(tester, inDialog(find.text('Rename')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Nothing was renamed'), findsOne);
      expect(server.writes, isEmpty);
    });

    for (final (name, change, label)
        in <(String, void Function(FakeReadarr), String)>[
          (
            'off',
            (server) => server.naming = record('config_naming'),
            'Preview rename (renaming is off on the server)',
          ),
          (
            'unreadable',
            (server) => server.overrides['config/naming'] = FakeReadarr.body(
              '',
              status: 500,
            ),
            "Preview rename (the server's naming setting was not read)",
          ),
        ]) {
      testWidgets('no rename is offered with the setting $name', (
        tester,
      ) async {
        change(server);
        await open(tester, _authorScreen);
        await tap(tester, find.byTooltip('More actions'));

        final item = tester.widget<PopupMenuItem<Object?>>(
          find.ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate((w) => w is PopupMenuItem),
          ),
        );
        expect(item.enabled, isFalse);
        expect(find.text('Preview retag'), findsOne);
        expect(server.writes, isEmpty);
      });
    }

    testWidgets('nothing is renamed once renaming is turned off', (
      tester,
    ) async {
      await open(tester, _authorScreen);
      await menu(tester, 'Preview rename');
      await tap(tester, find.text('Rename 2 files'));
      await tester.pumpAndSettle();
      server.naming = record('config_naming');
      await tap(tester, inDialog(find.text('Rename')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Renaming files is turned off'), findsOne);
      expect(find.text('Rename 2 files'), findsNothing);
      expect(server.writes, isEmpty);
    });

    testWidgets('an empty preview says what the server lists', (tester) async {
      server.retagPreview = records('retag_preview_empty');
      await open(tester, _bookScreen);
      await menu(tester, 'Preview retag');

      expect(find.textContaining('Calibre manages them'), findsOne);
    });
  });

  group('at 320 dp and twice the text size', () {
    void longNames() {
      server.renamePreview = [
        {
          ...server.renamePreview.first,
          'existingPath': '/books/Author/$_longName',
          'newPath': '/books/Author/New.$_longName',
        },
      ];
    }

    for (final trueBlack in [false, true]) {
      final theme = trueBlack ? 'true black' : 'light and dark';

      void dark(WidgetTester tester) {
        if (!trueBlack) return;
        screens.darkTheme = ArrTheme.dark(trueBlack: true);
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      }

      testWidgets('the rename preview is readable in $theme', (tester) async {
        final handle = tester.ensureSemantics();
        longNames();
        dark(tester);
        await open(
          tester,
          _bookScreen,
          size: const Size(narrowWidth, 640),
          textScale: largestTextScale,
        );
        await menu(tester, 'Preview rename');

        expect(tester.takeException(), isNull);
        expectTextFits(find.textContaining('A.Very.Long.File.Name'));
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
        handle.dispose();
      });

      testWidgets('the edition choice is readable in $theme', (tester) async {
        final handle = tester.ensureSemantics();
        dark(tester);
        await open(
          tester,
          _bookScreen,
          size: const Size(narrowWidth, 640),
          textScale: largestTextScale,
        );
        await scrollTo(tester, find.text('Change edition'));
        await tap(tester, find.text('Change edition'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
        handle.dispose();
      });
    }
  });
}

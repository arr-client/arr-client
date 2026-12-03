// What the user can do on the author and book screens (spec stories 5 and 8),
// over the module's own adapters and the recorded server.

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'author_screens_test.dart' show filePath, named;
import 'support.dart';

const _authorScreen = ModuleRoute(
  instanceId: instanceId,
  path: 'readarr/authors/1',
);

const _bookScreen = ModuleRoute(
  instanceId: instanceId,
  path: 'readarr/books/8',
);

const _delete = 'Delete the file 40.epub';

/// A server that answers no write until [answer] completes and, once
/// [holdFiles] is set, no read of the files until [files] does.
class _SlowReadarr extends FakeReadarr {
  // Made in the test, so that they complete in the test's own zone.
  final answer = Completer<void>();
  final files = Completer<void>();
  var holdFiles = false;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    if (request.method != HttpMethod.get) {
      await answer.future;
    } else if (holdFiles && request.path.endsWith('/bookfile')) {
      await files.future;
    }
    return super.send(request);
  }
}

void main() {
  late FakeReadarr server;
  late Screens screens;

  setUp(() {
    server = named();
    screens = Screens(server: server);
  });

  Future<void> open(WidgetTester tester, ModuleRoute route) async {
    tester.view.physicalSize = const Size(400, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await screens.open(tester, route);
  }

  // Progress indicators never settle.
  Future<void> step(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
  }

  Future<void> choose(WidgetTester tester, String entry) async {
    await tester.tap(find.byTooltip('More actions'));
    await step(tester);
    await tester.tap(find.text(entry));
    await step(tester);
  }

  String name(ServiceRequest request) =>
      '${request.method.name} ${request.path.replaceFirst('api/v1/', '')}';

  List<String> written() => [
    for (final request in server.writes) name(request),
  ];

  int count(String request) =>
      server.requests.where((sent) => name(sent) == request).length;

  SwitchListTile toggle(WidgetTester tester) =>
      tester.widget(find.byType(SwitchListTile));

  group('monitoring', () {
    testWidgets('an author is written whole, and read again', (tester) async {
      await open(tester, _authorScreen);
      final reads = count('get book');

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      expect(written(), ['put author/1']);
      expect(
        (sentBody(server.writes.single)! as Map<String, Object?>)['monitored'],
        isFalse,
      );
      expect(find.text('The author is no longer monitored'), findsOneWidget);
      expect(count('get book'), reads + 1);
    });

    testWidgets('a book is written on its own, and the author screen below '
        'is read again', (tester) async {
      await open(tester, _authorScreen);
      await screens.open(tester, _bookScreen);
      final reads = count('get author/1');
      final books = count('get book');

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      expect(written(), ['put book/monitor']);
      expect(sentBody(server.writes.single), {
        'bookIds': [8],
        'monitored': false,
      });
      expect(find.text('The book is no longer monitored'), findsOneWidget);
      expect(count('get author/1'), greaterThan(reads));
      expect(count('get book'), greaterThan(books));
    });

    testWidgets('a change to an author reaches the book open beneath', (
      tester,
    ) async {
      await open(tester, _bookScreen);
      await screens.open(tester, _authorScreen);
      final reads = count('get book/8');
      final files = count('get bookfile');

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      expect(count('get book/8'), reads + 1);
      expect(count('get bookfile'), files + 1);
    });

    testWidgets('a refused change is taken back', (tester) async {
      await open(tester, _bookScreen);
      server.writeAnswer = FakeReadarr.body('', status: 403, write: true);

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      expect(toggle(tester).value, isTrue);
      expect(written(), ['put book/monitor']);
    });
  });

  for (final (screen, route, command, ids) in [
    ('author', _authorScreen, 'AuthorSearch', {'authorId': 1}),
    (
      'book',
      _bookScreen,
      'BookSearch',
      {
        'bookIds': [8],
      },
    ),
  ]) {
    testWidgets('the $screen screen searches automatically', (tester) async {
      server.command = record(commandFixtures[command]!);
      await open(tester, route);

      await tester.tap(find.text('Search automatically'));
      await step(tester);

      expect(sentBody(server.writes.single), {'name': command, ...ids});
      await screens.back(tester);
    });
  }

  testWidgets('both screens open an interactive search of what they show', (
    tester,
  ) async {
    await open(tester, _authorScreen);
    await tester.tap(find.text('Interactive search'));
    await screens.open(tester, _bookScreen);
    await tester.tap(find.text('Interactive search'));

    expect(screens.navigator.opened, [
      ('releases', MediaTarget(authorRef(1))),
      ('releases', MediaTarget(bookRef(8))),
    ]);
  });

  testWidgets('an author deleted by the user leaves its screen without reading '
      'it again', (tester) async {
    await open(tester, _authorScreen);
    await choose(tester, 'Delete author');
    final reads = count('get author/1');

    screens.navigator.deleted = true;
    screens.navigator.closed.complete();
    await tester.pumpAndSettle();

    expect(find.byTooltip('More actions'), findsNothing);
    expect(count('get author/1'), reads);
  });

  testWidgets('an author is edited and deleted by the app, and read again '
      'after', (tester) async {
    await open(tester, _authorScreen);
    await choose(tester, 'Edit author');
    await choose(tester, 'Delete author');
    final reads = count('get author/1');

    screens.navigator.closed.complete();
    await tester.pumpAndSettle();

    expect(screens.navigator.opened, [
      ('edit', authorRef(1)),
      ('delete', authorRef(1)),
    ]);
    expect(count('get author/1'), greaterThan(reads));
    expect(server.writes, isEmpty);
  });

  testWidgets('a book is deleted by the app; it has no settings of its own '
      'to edit, nor files to rescan', (tester) async {
    await open(tester, _bookScreen);
    await tester.tap(find.byTooltip('More actions'));
    await step(tester);
    expect(find.text('Edit author'), findsNothing);
    expect(find.text('Rescan files'), findsNothing);

    await tester.tap(find.text('Delete book'));
    await step(tester);

    expect(screens.navigator.opened, [('delete', bookRef(8))]);
  });

  // Delete among them: nothing is destroyed on the strength of saved data.
  for (final (screen, route, delete) in [
    ('author', _authorScreen, 'Delete author'),
    ('book', _bookScreen, 'Delete book'),
  ]) {
    testWidgets('the menu of the $screen screen does not open on saved data', (
      tester,
    ) async {
      await open(tester, route);
      await screens.back(tester);
      server.goOffline();
      await screens.open(tester, route);
      expect(find.textContaining('Saved data from'), findsOneWidget);

      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();
      expect(find.text(delete), findsNothing);

      server.always = null;
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();
      expect(find.text(delete), findsOneWidget);
    });
  }

  for (final (screen, route, entry, command) in [
    ('author', _authorScreen, 'Refresh metadata', 'RefreshAuthor'),
    ('author', _authorScreen, 'Rescan files', 'RescanFolders'),
    ('book', _bookScreen, 'Refresh metadata', 'RefreshBook'),
  ]) {
    testWidgets('$entry on the $screen screen starts $command', (tester) async {
      server.command = record(commandFixtures[command]!);
      await open(tester, route);

      await choose(tester, entry);

      expect(
        (sentBody(server.writes.single)! as Map<String, Object?>)['name'],
        command,
      );
      await screens.back(tester);
    });
  }

  group('deleting a file', () {
    Future<void> ask(WidgetTester tester) async {
      await open(tester, _bookScreen);
      await tester.tap(find.byTooltip(_delete));
      await tester.pumpAndSettle();
    }

    Future<void> confirm(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(FilledButton, 'Delete file'));
      await tester.pumpAndSettle();
    }

    testWidgets('names the file, and cancelling sends nothing', (tester) async {
      await ask(tester);

      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(filePath),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('this file of Eighth'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(server.writes, isEmpty);
    });

    testWidgets('sends it once, and reads the files again', (tester) async {
      await ask(tester);
      final reads = count('get bookfile');
      server.bookFiles.removeWhere((file) => file['id'] == 1);

      await confirm(tester);

      expect(written(), ['delete bookfile/1']);
      expect(find.text('The file was deleted'), findsOneWidget);
      expect(count('get bookfile'), reads + 1);
      expect(find.byTooltip(_delete), findsNothing);
      expect(find.text('No files'), findsOneWidget);
    });

    testWidgets('sends nothing if the file is no longer the one listed', (
      tester,
    ) async {
      await ask(tester);
      byId(server.bookFiles, 1)['path'] = '/redacted/other.mobi';
      // As pulling down does, while the dialog is open.
      await tester
          .widget<RefreshIndicator>(
            find.byType(RefreshIndicator, skipOffstage: false),
          )
          .onRefresh();
      await tester.pumpAndSettle();

      await confirm(tester);

      expect(server.writes, isEmpty);
      expect(find.textContaining('Nothing was deleted'), findsOneWidget);
    });

    testWidgets('sends nothing if the list has gone out of date meanwhile', (
      tester,
    ) async {
      await ask(tester);
      // The same file is still shown, but the server did not just list it.
      server.overrides['bookfile'] = FakeReadarr.body('{}', status: 500);
      await tester
          .widget<RefreshIndicator>(
            find.byType(RefreshIndicator, skipOffstage: false),
          )
          .onRefresh();
      await tester.pumpAndSettle();

      await confirm(tester);

      expect(server.writes, isEmpty);
      expect(find.textContaining('Nothing was deleted'), findsOneWidget);
    });

    testWidgets('holds every file back until one is deleted and the files '
        'are read again', (tester) async {
      // As the parts of an audiobook: two files of one book.
      final slow = _SlowReadarr();
      slow.bookFiles.add({
        ...byId(slow.bookFiles, 1),
        'id': 90,
        'path': '/redacted/41.epub',
      });
      screens = Screens(server: slow);
      bool enabled(String tooltip) =>
          tester
              .widget<IconButton>(
                find.ancestor(
                  of: find.byTooltip(tooltip),
                  matching: find.byType(IconButton),
                ),
              )
              .onPressed !=
          null;
      await open(tester, _bookScreen);
      await tester.tap(find.byTooltip(_delete));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Delete file'));
      await step(tester);

      expect(enabled(_delete), isFalse);
      expect(enabled('Delete the file 41.epub'), isFalse);

      // The server has answered, but not yet said what is left.
      slow.holdFiles = true;
      slow.answer.complete();
      await step(tester);
      expect(slow.writes.map(name), ['delete bookfile/1']);
      expect(enabled(_delete), isFalse);
      expect(enabled('Delete the file 41.epub'), isFalse);

      slow.files.complete();
      await tester.pumpAndSettle();
      expect(enabled('Delete the file 41.epub'), isTrue);
    });

    testWidgets('that fails says why, and can be asked for again', (
      tester,
    ) async {
      await ask(tester);
      server.writeAnswer = FakeReadarr.body('', status: 403, write: true);

      await confirm(tester);

      final context = tester.element(find.byType(Scaffold).last);
      expect(
        find.text(failureMessage(context, const Forbidden())),
        findsOneWidget,
      );
      expect(written(), ['delete bookfile/1']);
      expect(find.byTooltip(_delete), findsOneWidget);
    });
  });
}

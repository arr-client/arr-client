import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readarr/src/models/unmapped_record.dart';
import 'package:readarr/src/screens/unconfirmed_imports.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import '../contract/unmapped_support.dart';
import 'support.dart';

const _route = ModuleRoute(instanceId: instanceId, path: 'readarr/unmapped');

const _first = 'file 1.epub';

void main() {
  late Screens screens;

  setUp(() {
    screens = Screens();
    screens.server
      ..holdUnmapped()
      ..command = record('unmapped_command_add_missing');
  });

  FakeReadarr server() => screens.server;

  void size(WidgetTester tester, [Size size = const Size(400, 1600)]) {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> open(WidgetTester tester) async {
    size(tester);
    await screens.open(tester, _route);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder.first);
    await tester.pumpAndSettle();
    await tester.tap(finder.first);
    await tester.pumpAndSettle();
  }

  Finder dialogButton(String label) =>
      find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

  Future<void> start(WidgetTester tester, String label) async {
    await tester.tap(dialogButton(label));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  String finished([String outcome = 'successful']) => jsonEncode({
    ...server().command,
    'status': 'completed',
    'result': outcome,
  });

  void commandEnds() {
    server().overrides['command/${server().command['id']}'] = FakeReadarr.body(
      finished(),
    );
  }

  Future<void> poll(WidgetTester tester) async {
    await tester.pump(CommandFollower.pollEvery);
    await tester.pumpAndSettle();
  }

  Future<void> reachImport(WidgetTester tester) async {
    await tap(tester, find.text('Match'));
    final book = byId(server().books, 8);
    final author = byId(server().authors, book['authorId']! as int);
    await tap(tester, find.text('Author'));
    await tap(
      tester,
      find.widgetWithText(ListTile, author['authorName']! as String),
    );
    await tap(tester, find.text('Book'));
    await tester.enterText(find.byType(TextField), book['title']! as String);
    await tester.pumpAndSettle();
    await tap(tester, find.widgetWithText(ListTile, book['title']! as String));
    await tap(tester, find.text('Edition'));
    await tap(tester, find.byType(ListTile));
  }

  Future<void> chooseMatch(WidgetTester tester) async {
    await reachImport(tester);
    await tap(tester, find.widgetWithText(FilledButton, 'Import'));
  }

  testWidgets('lists name, folder, size and quality', (tester) async {
    await open(tester);

    expect(find.text('3 unmatched files'), findsOneWidget);
    expect(find.text(_first), findsOneWidget);
    expect(find.text('$booksRoot/loose'), findsNWidgets(3));
    expect(find.textContaining('EPUB'), findsNWidgets(3));
    expect(server().writes, isEmpty);
  });

  testWidgets('an empty list says so', (tester) async {
    server().unmapped = [];

    await open(tester);

    expect(find.text('The server has no unmatched files.'), findsOneWidget);
  });

  testWidgets('Add missing asks, then follows the scan to its end', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.text('Add missing authors'));

    expect(find.textContaining('scans its root folders'), findsOneWidget);
    expect(server().writes, isEmpty);

    await tap(tester, dialogButton('Cancel'));
    expect(server().writes, isEmpty);

    await tap(tester, find.text('Add missing authors'));
    await start(tester, 'Add missing authors');

    expect(server().writes, hasLength(1));
    final button = find.widgetWithText(FilledButton, 'Add missing authors');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);

    server().unmapped.removeAt(0);
    commandEnds();
    await poll(tester);

    expect(find.textContaining('1 file is no longer unmatched.'), findsOne);
    expect(find.text('2 unmatched files'), findsOneWidget);
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
  });

  testWidgets('a scan that fails claims no result', (tester) async {
    await open(tester);
    await tap(tester, find.text('Add missing authors'));
    await start(tester, 'Add missing authors');

    server().overrides['command/${server().command['id']}'] = FakeReadarr.body(
      finished('unsuccessful'),
    );
    await poll(tester);

    expect(find.textContaining('no longer unmatched'), findsNothing);
    expect(find.textContaining('matched none'), findsNothing);
  });

  testWidgets('a delete asks and names the file', (tester) async {
    await open(tester);
    await tap(tester, find.text('Delete file'));

    expect(dialogButton('$booksRoot/loose/$_first'), findsOneWidget);
    expect(find.textContaining('deletes this file'), findsOneWidget);
    await tap(tester, dialogButton('Cancel'));
    expect(server().writes, isEmpty);

    await tap(tester, find.text('Delete file'));
    await tap(tester, dialogButton('Delete file'));

    expect(server().writes.single.method, HttpMethod.delete);
  });

  testWidgets('a file is matched through author, book and edition', (
    tester,
  ) async {
    await open(tester);
    await chooseMatch(tester);

    expect(dialogButton('$booksRoot/loose/$_first'), findsOneWidget);
    expect(find.textContaining('no other file is deleted'), findsOneWidget);
    expect(server().writes, isEmpty);

    await start(tester, 'Import');

    final sent = sentBody(server().writes.single)! as Map<String, Object?>;
    final file = (sent['files']! as List).single as Map<String, Object?>;
    expect(file['path'], '$booksRoot/loose/$_first');
    expect(file['bookId'], 8);
    expect(find.text('Importing $_first'), findsOneWidget);

    server().importUnmapped(server().unmapped.first['id']! as int, 8);
    commandEnds();
    await poll(tester);

    expect(find.textContaining('$_first is now a file of'), findsOneWidget);
    expect(find.text('2 unmatched files'), findsOneWidget);
  });

  testWidgets('an import that links nothing is said to have failed', (
    tester,
  ) async {
    await open(tester);
    await chooseMatch(tester);
    await start(tester, 'Import');
    commandEnds();
    await poll(tester);

    expect(
      find.text('The server did not import $_first. It is still unmatched.'),
      findsOneWidget,
    );
  });

  testWidgets('a file that left the list is not imported', (tester) async {
    await open(tester);
    await chooseMatch(tester);
    server().unmapped.removeAt(0);
    await tap(tester, dialogButton('Import'));

    expect(server().writes, isEmpty);
    expect(find.textContaining('Nothing was imported.'), findsOneWidget);
    expect(find.text('2 unmatched files'), findsOneWidget);
  });

  Finder action(String label) => find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
  );

  bool enabled(WidgetTester tester, String label, [int at = 0]) =>
      tester.widget<ButtonStyleButton>(action(label).at(at)).enabled;

  Future<void> importAnswered(WidgetTester tester) async {
    await open(tester);
    await chooseMatch(tester);
    await tap(tester, dialogButton('Import'));
  }

  const unconfirmed =
      'The import of $_first could not be confirmed. Refresh and check the '
      'book.';
  const held = 'An import of this file was not confirmed';

  Future<void> expectHeld(WidgetTester tester) async {
    expect(find.text(unconfirmed), findsOneWidget);
    expect(find.textContaining(held), findsOneWidget);
    expect(find.textContaining('did not import'), findsNothing);
    expect(find.textContaining('Nothing was imported'), findsNothing);
    expect(enabled(tester, 'Match'), isFalse);
    expect(enabled(tester, 'Delete file'), isFalse);
    expect(enabled(tester, 'Match', 1), isTrue);
    expect(enabled(tester, 'Delete file', 1), isTrue);

    await screens.back(tester);
    await screens.open(tester, _route);

    expect(find.textContaining(held), findsOneWidget);
    expect(enabled(tester, 'Match'), isFalse);
    expect(enabled(tester, 'Delete file'), isFalse);
  }

  for (final status in [500, 502]) {
    testWidgets('a start answered $status is not confirmed', (tester) async {
      server().writeAnswer = FakeReadarr.body('', status: status, write: true);

      await importAnswered(tester);

      expect(server().writes, hasLength(1));
      await expectHeld(tester);
    });
  }

  testWidgets('a refused start imported nothing and locks nothing', (
    tester,
  ) async {
    server().writeAnswer = FakeReadarr.body('[]', status: 400, write: true);

    await importAnswered(tester);

    expect(find.textContaining('Nothing was imported.'), findsOneWidget);
    expect(find.textContaining(held), findsNothing);
    expect(enabled(tester, 'Match'), isTrue);
    expect(enabled(tester, 'Delete file'), isTrue);
  });

  testWidgets('a lost command is not confirmed', (tester) async {
    await open(tester);
    await chooseMatch(tester);
    await start(tester, 'Import');
    server().overrides['command/${server().command['id']}'] = FakeReadarr.body(
      '',
      status: 404,
    );
    await poll(tester);

    await expectHeld(tester);
  });

  for (final status in ['failed', 'aborted', 'cancelled', 'orphaned']) {
    testWidgets('a command that ends $status is not confirmed', (tester) async {
      await open(tester);
      await chooseMatch(tester);
      await start(tester, 'Import');
      server().overrides['command/${server().command['id']}'] =
          FakeReadarr.body(jsonEncode({...server().command, 'status': status}));
      await poll(tester);

      await expectHeld(tester);
    });
  }

  testWidgets('an import whose result cannot be read is not confirmed', (
    tester,
  ) async {
    await open(tester);
    await chooseMatch(tester);
    await start(tester, 'Import');
    server().overrides['bookfile'] = FakeReadarr.body('', status: 500);
    commandEnds();
    await poll(tester);

    server().overrides.remove('bookfile');
    await tap(tester, find.byTooltip('Refresh'));
    await expectHeld(tester);
  });

  testWidgets('nothing else can be sent while an import runs', (tester) async {
    await open(tester);
    await chooseMatch(tester);
    await start(tester, 'Import');

    for (var card = 0; card < 3; card++) {
      expect(enabled(tester, 'Match', card), isFalse);
      expect(enabled(tester, 'Delete file', card), isFalse);
    }
    expect(enabled(tester, 'Add missing authors'), isFalse);
    await tester.tap(action('Match').at(1), warnIfMissed: false);
    await tester.tap(action('Delete file').at(1), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(AlertDialog), findsNothing);
    expect(server().writes, hasLength(1));

    commandEnds();
    await poll(tester);
    expect(enabled(tester, 'Match'), isTrue);
    expect(enabled(tester, 'Delete file'), isTrue);
  });

  testWidgets('a list that could not be read again locks its cards', (
    tester,
  ) async {
    await open(tester);
    server().goOffline();

    await tap(tester, find.byTooltip('Refresh'));

    for (var card = 0; card < 3; card++) {
      expect(enabled(tester, 'Match', card), isFalse);
      expect(enabled(tester, 'Delete file', card), isFalse);
    }
    expect(enabled(tester, 'Add missing authors'), isFalse);
  });

  for (final flag in [true, null]) {
    testWidgets('no scan is offered with a Calibre flag of $flag', (
      tester,
    ) async {
      server()
        ..calibreRoot(flag)
        ..writeTags(books: 'allFiles');
      await open(tester);

      await tap(tester, find.text('Add missing authors'));

      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.textContaining('Writing tags in a Calibre library can rename'),
        findsOneWidget,
      );
      expect(server().writes, isEmpty);
    });
  }

  testWidgets('a scan that cannot be checked is not sent', (tester) async {
    await open(tester);
    server().overrides['rootfolder'] = FakeReadarr.body('', status: 500);

    await tap(tester, find.text('Add missing authors'));

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.textContaining('could not read the root folders'), findsOne);
    expect(server().writes, isEmpty);
  });

  testWidgets('settings changed while the scan was asked refuse it', (
    tester,
  ) async {
    server().calibreRoot();
    await open(tester);
    await tap(tester, find.text('Add missing authors'));
    server().writeTags(books: 'sync');

    await tap(tester, dialogButton('Add missing authors'));

    expect(find.textContaining('Nothing was sent.'), findsOneWidget);
    expect(server().writes, isEmpty);
  });

  const removes = 'is set to remove every tag';
  const unread = 'could not read whether this server removes every tag';

  for (final (name, arrange, warning) in <(String, void Function(), String?)>[
    ('on', () => server().writeTags(audio: 'allFiles', scrub: true), removes),
    (
      'unreadable',
      () => server().overrides['config/metadataprovider'] = FakeReadarr.body(
        '',
        status: 500,
      ),
      unread,
    ),
    ('off', () {}, null),
  ]) {
    testWidgets('both questions with tag removal $name', (tester) async {
      arrange();
      await open(tester);

      Future<void> check() async {
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(
          find.textContaining(removes),
          warning == removes ? findsOneWidget : findsNothing,
        );
        expect(
          find.textContaining(unread),
          warning == unread ? findsOneWidget : findsNothing,
        );
        await tap(tester, dialogButton('Cancel'));
      }

      await tap(tester, find.text('Add missing authors'));
      await check();
      await chooseMatch(tester);
      await check();
      expect(server().writes, isEmpty);
    });
  }

  testWidgets('tag removal turned on during a question asks again', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.text('Add missing authors'));
    server().writeTags(audio: 'allFiles', scrub: true);

    await tap(tester, dialogButton('Add missing authors'));
    expect(find.textContaining(removes), findsOneWidget);
    expect(server().writes, isEmpty);
    await tap(tester, dialogButton('Cancel'));

    server().writeTags(scrub: false);
    await chooseMatch(tester);
    server().writeTags(audio: 'allFiles', scrub: true);
    await tap(tester, dialogButton('Import'));
    expect(find.textContaining(removes), findsOneWidget);
    expect(server().writes, isEmpty);

    await start(tester, 'Import');
    expect(server().writes, hasLength(1));
    commandEnds();
    await poll(tester);
  });

  UnmappedFile first() => UnmappedFile(
    id: server().unmapped.first['id']! as int,
    path: server().unmapped.first['path']! as String,
    size: 0,
  );

  UnconfirmedImports locks() =>
      screens.module.unconfirmedFor(screens.harness.context);

  testWidgets('a lock set elsewhere locks the card at once', (tester) async {
    await open(tester);
    expect(enabled(tester, 'Match'), isTrue);

    locks().add(first());
    await tester.pump();

    expect(find.textContaining(held), findsOneWidget);
    expect(enabled(tester, 'Match'), isFalse);
    expect(enabled(tester, 'Delete file'), isFalse);
    expect(enabled(tester, 'Match', 1), isTrue);
  });

  testWidgets('a tap before the card is rebuilt asks nothing', (tester) async {
    await open(tester);
    await tester.ensureVisible(find.text('Delete file').first);
    await tester.pumpAndSettle();

    locks().add(first());
    await tester.tap(action('Match').first);
    await tester.tap(action('Delete file').first);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Match file'), findsNothing);
    expect(server().writes, isEmpty);
  });

  testWidgets('a delete asked before a lock is not sent', (tester) async {
    await open(tester);
    await tap(tester, find.text('Delete file'));

    locks().add(first());
    await tap(tester, dialogButton('Delete file'));

    expect(server().writes, isEmpty);
  });

  testWidgets('a match chosen before a lock is not sent', (tester) async {
    await open(tester);
    await reachImport(tester);

    locks().add(first());
    await tap(tester, find.widgetWithText(FilledButton, 'Import'));
    await tap(tester, dialogButton('Import'));

    expect(server().writes, isEmpty);
  });

  testWidgets('leaving while the file is read keeps it locked', (tester) async {
    await open(tester);
    await chooseMatch(tester);
    final gate = Completer<void>();
    server()
      ..holdPath = 'bookfile'
      ..holdRead = gate;

    await tester.tap(dialogButton('Import'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(locks().holds(first()), isTrue);

    await screens.back(tester);
    await screens.open(tester, _route);

    expect(find.textContaining(held), findsOneWidget);
    expect(enabled(tester, 'Match'), isFalse);
    expect(enabled(tester, 'Delete file'), isFalse);

    gate.complete();
    await tester.pumpAndSettle();
    expect(server().writes, hasLength(1));
  });

  testWidgets('a second tap on Import asks only once', (tester) async {
    await open(tester);
    await reachImport(tester);
    final gate = Completer<void>();
    server()
      ..holdPath = 'config/metadataprovider'
      ..holdRead = gate;
    final import = find.widgetWithText(FilledButton, 'Import');

    await tester.tap(import);
    await tester.pump();
    await tester.tap(import);
    await tester.pump();
    gate.complete();
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('a Calibre file has no actions', (tester) async {
    server().unmappedRoots = [
      {...server().unmappedRoots!.single, 'isCalibreLibrary': true},
    ];

    await open(tester);

    expect(find.textContaining('Calibre library'), findsNWidgets(3));
    expect(find.text('Match'), findsNothing);
    expect(find.text('Delete file'), findsNothing);
  });

  testWidgets('a failed first read offers to try again', (tester) async {
    server().goOffline();

    await open(tester);
    expect(find.text('Retry'), findsOneWidget);

    server().always = null;
    await tap(tester, find.text('Retry'));
    expect(find.text(_first), findsOneWidget);
  });

  for (final (name, theme) in [
    ('light', ArrTheme.light()),
    ('dark', ArrTheme.dark()),
    ('true black', ArrTheme.dark(trueBlack: true)),
  ]) {
    testWidgets('fits a small phone at 200% text in $name', (tester) async {
      screens.theme = theme;
      size(tester, const Size(320, 568));
      final handle = tester.ensureSemantics();

      await screens.open(tester, _route, textScale: 2);

      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      await tester.scrollUntilVisible(find.text('Match').first, 150);
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await tap(tester, find.text('Match'));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await tap(tester, find.text('Author'));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      expect(tester.takeException(), isNull);
      handle.dispose();
    });
  }
}

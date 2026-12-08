import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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

  Future<void> chooseMatch(WidgetTester tester) async {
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

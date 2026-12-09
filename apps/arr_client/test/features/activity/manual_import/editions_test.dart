library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/support.dart';
import '../queue/support.dart';
import 'support.dart';

const _paperback = Edition(
  id: 1,
  foreignId: 'paper',
  title: 'Paperback printing',
  monitored: true,
  format: 'Paperback',
  language: 'eng',
  publisher: 'Example Press',
  isbn: '9780000000001',
  pageCount: 300,
);

const _audio = Edition(
  id: 2,
  foreignId: 'audio',
  title: 'Audio recording',
  monitored: false,
  format: 'Audiobook',
  asin: 'B000000000',
);

const _audioLine = 'Audio recording · Audiobook · ASIN B000000000';

void main() {
  late ImportModule module;
  late TestApp app;
  late FakeEditionQueue queue;

  Future<void> open(
    WidgetTester tester, {
    required List<String?> held,
    void Function(FakeEditionQueue queue)? prepare,
    Size size = const Size(400, 2400),
  }) async {
    useScreen(tester, size);
    queue = FakeEditionQueue();
    module = ImportModule(kind: MediaKind.author, queue: queue);
    app = await TestApp.start(tester, modules: [module]);
    module.instanceId = await app.add(module, 'Collection');
    queue.items = [
      entry(
        1,
        'A.Download',
        status: QueueStatus.completed,
        trackedState: TrackedState.importBlocked,
        severity: QueueSeverity.warning,
        needsManualImport: true,
      ),
    ];
    module.films.items = [author(module.ref(1), 'Writer')];
    module.films.episodes[1] = [book(module.ref(7, MediaKind.book), 'Novel')];
    queue.editions[7] = const [_paperback, _audio];
    queue.files = [
      for (final (index, edition) in held.indexed)
        switch (candidate('part$index.mp3', match: module.ref(1), bookId: 7)) {
          final file when edition != null => queue.onEdition(file, edition),
          final file => file,
        },
    ];
    prepare?.call(queue);
    await app.pump(tester);
    await go(tester, 'Activity');
    await tester.tap(find.text('A.Download'));
    await step(tester);
    await tester.tap(find.text('Import files'));
    await step(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await step(tester);
    await tester.tap(finder);
    await step(tester);
  }

  Finder button(String label) => find.ancestor(
    of: find.text(label),
    matching: find.bySubtype<ButtonStyleButton>(),
  );

  bool enabled(WidgetTester tester, String label) =>
      tester.widget<ButtonStyleButton>(button(label)).enabled;

  testWidgets('shows the edition a file is on', (tester) async {
    await open(tester, held: ['paper']);

    expect(
      find.text(
        'Paperback printing · Paperback · eng · Example Press · '
        'ISBN 9780000000001 · 300 pages',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Importing makes it'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('puts every file of the book on the chosen edition', (
    tester,
  ) async {
    await open(tester, held: ['paper', 'paper']);
    await tap(tester, button('Select all ready'));

    await tap(tester, find.textContaining('Paperback printing').first);
    expect(
      find.text('The edition is used for every file matched to this book.'),
      findsOneWidget,
    );
    await tap(tester, find.text('Audio recording'));

    expect(queue.reprocessed.map(queue.importEditionId), ['audio', 'audio']);
    expect(find.text(_audioLine), findsNWidgets(2));
    expect(find.textContaining('Importing makes it'), findsNWidgets(2));

    await tap(tester, button('Import 2 files'));
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.textContaining('Edition: $_audioLine'),
      ),
      findsNWidgets(2),
    );
    expect(queue.imports, isEmpty);
    await tap(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Import 2 files'),
      ),
    );

    expect(queue.imports.single.map(queue.importEditionId), ['audio', 'audio']);
    await app.stop(tester);
  });

  testWidgets('resolves files held on different editions', (tester) async {
    await open(tester, held: ['paper', 'audio']);
    await tap(tester, button('Select all ready'));
    expect(
      find.textContaining('Choose the edition on one of them'),
      findsOneWidget,
    );
    expect(enabled(tester, 'Import 2 files'), isFalse);

    await tap(tester, find.textContaining('Paperback printing'));
    await tap(tester, find.text('Paperback printing').last);

    expect(queue.reprocessed.single.path, endsWith('part1.mp3'));
    expect(find.textContaining('Choose the edition on one'), findsNothing);
    expect(enabled(tester, 'Import 2 files'), isTrue);
    await app.stop(tester);
  });

  testWidgets('puts a file without an edition on one', (tester) async {
    await open(tester, held: [null]);

    await tap(tester, find.text('Edition'));
    await tap(tester, find.text('Audio recording'));

    expect(find.text(_audioLine), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('keeps the choice when the server cannot check it', (
    tester,
  ) async {
    await open(
      tester,
      held: ['paper'],
      prepare: (queue) => queue.reprocessFailure = const Unreachable(),
    );

    await tap(tester, find.textContaining('Paperback printing'));
    await tap(tester, find.text('Audio recording'));

    expect(find.text(_audioLine), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('cannot choose an edition when they cannot be read', (
    tester,
  ) async {
    await open(
      tester,
      held: ['paper'],
      prepare: (queue) => queue.editionsFailure = const Unreachable(),
    );

    final fact = tester.widget<ListTile>(
      find.ancestor(of: find.text('Edition'), matching: find.byType(ListTile)),
    );
    expect(fact.onTap, isNull);
    expect(
      find.textContaining("The book's editions could not be loaded."),
      findsOneWidget,
    );

    queue.editionsFailure = null;
    await tap(tester, find.text('Try loading again'));

    expect(find.textContaining('could not be loaded'), findsNothing);
    expect(find.textContaining('Paperback printing'), findsOneWidget);
    await app.stop(tester);
  });
}

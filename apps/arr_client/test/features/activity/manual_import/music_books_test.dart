/// Manual import of music and books (spec story 8, scenario 4), which deletes
/// files the library has.
library;

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/support.dart';
import '../queue/support.dart';
import 'support.dart';

void main() {
  late ImportModule module;
  late TestApp app;
  late FakeImportQueue queue;

  Future<void> start(
    WidgetTester tester,
    MediaKind kind, {
    Size size = const Size(400, 1600),
  }) async {
    useScreen(tester, size);
    module = ImportModule(kind: kind);
    queue = module.queue;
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
    if (kind == MediaKind.artist) {
      module.films.items = [
        artist(module.ref(1), 'Band'),
        artist(module.ref(2), 'Choir'),
      ];
      module.films.episodes[1] = [
        album(module.ref(5, MediaKind.album), 'First', type: 'Album'),
        album(module.ref(6, MediaKind.album), 'Second', type: 'EP'),
      ];
      module.films.episodes[2] = [];
      queue.tracks[50] = const [
        ImportTrack(
          id: 501,
          title: 'Opening',
          number: '1',
          discNumber: 1,
          hasFile: true,
        ),
        ImportTrack(
          id: 502,
          title: 'Closing',
          number: '2',
          discNumber: 1,
          hasFile: false,
        ),
      ];
      queue.tracks[60] = const [
        ImportTrack(
          id: 601,
          title: 'Other',
          number: '1',
          discNumber: 1,
          hasFile: false,
        ),
      ];
    } else {
      module.films.items = [author(module.ref(1), 'Writer')];
      module.films.episodes[1] = [
        book(module.ref(7, MediaKind.book), 'Novel', size: 1000),
        book(module.ref(8, MediaKind.book), 'Sequel'),
      ];
    }
  }

  Finder button(String label) => find.ancestor(
    of: find.text(label),
    matching: find.bySubtype<ButtonStyleButton>(),
  );

  bool enabled(WidgetTester tester, String label) =>
      tester.widget<ButtonStyleButton>(button(label)).enabled;

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await step(tester);
    await tester.tap(finder);
    await step(tester);
  }

  Future<void> open(WidgetTester tester) async {
    await app.pump(tester);
    await go(tester, 'Activity');
    await tap(tester, find.text('A.Download'));
    await tap(tester, button('Import files'));
  }

  Finder inDialog(String text) =>
      find.descendant(of: find.byType(Dialog), matching: find.text(text));

  CheckboxListTile box(WidgetTester tester, String name) => tester.widget(
    find.ancestor(of: find.text(name), matching: find.byType(CheckboxListTile)),
  );

  ManualImportCandidate song(
    String name, {
    int? albumId = 5,
    int? release = 50,
    List<int> trackIds = const [501],
    int artistId = 1,
  }) => candidate(
    name,
    match: module.ref(artistId),
    albumId: albumId,
    albumReleaseId: release,
    trackIds: trackIds,
  );

  testWidgets('warns of deletion before music can be imported', (tester) async {
    await start(tester, MediaKind.artist);
    queue.files = [song('one.flac')];

    await open(tester);

    expect(
      find.textContaining('Importing deletes files. Collection deletes'),
      findsOneWidget,
    );
    expect(find.textContaining('for good'), findsOneWidget);
    expect(find.text('Band'), findsOneWidget);
    expect(find.text('First · Album'), findsOneWidget);
    expect(find.text('1 · Opening (has a file)'), findsOneWidget);
    expect(find.text('Languages'), findsOneWidget, reason: 'as the server');

    await tap(tester, find.text('one.flac'));
    await tap(tester, button('Import 1 file'));

    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.textContaining(
          'Collection deletes the file each chosen track already has, for good',
        ),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('past any recycle bin'), findsOneWidget);
    expect(
      find.textContaining('Band\nFirst · Album\n1 · Opening (has a file)'),
      findsOneWidget,
    );
    await tap(tester, inDialog('Cancel'));
    expect(queue.imports, isEmpty);

    await tap(tester, button('Import 1 file'));
    await tap(tester, inDialog('Import 1 file'));

    final sent = queue.imports.single.single;
    expect(sent.albumId, 5);
    expect(sent.albumReleaseId, 50);
    expect(sent.trackIds, [501]);
    await app.stop(tester);
  });

  testWidgets('has an album checked, and sends chosen tracks unchecked', (
    tester,
  ) async {
    await start(tester, MediaKind.artist);
    queue
      ..files = [song('one.flac')]
      // As Lidarr: it picks the release and the tracks of the album sent.
      ..evaluate = (sent) => song(
        'one.flac',
        albumId: sent.albumId,
        release: 60,
        trackIds: const [],
      );
    await open(tester);
    await tap(tester, find.text('one.flac'));

    await tap(tester, find.text('First · Album'));
    await tap(tester, inDialog('Second · EP'));

    expect(queue.reprocessed.single.albumId, 6);
    expect(queue.reprocessed.single.albumReleaseId, isNull);
    expect(queue.reprocessed.single.trackIds, isEmpty);
    expect(box(tester, 'one.flac').value, isFalse);
    expect(find.text('Choose tracks to import this file.'), findsOneWidget);

    await tap(tester, find.text('Tracks'));
    expect(inDialog('1 · Opening'), findsNothing, reason: 'another release');
    await tap(tester, inDialog('1 · Other'));
    await tap(tester, inDialog('Use selection'));

    expect(queue.reprocessed, hasLength(1), reason: 'tracks are not checked');
    expect(
      find.text('The server has not checked this correction.'),
      findsOneWidget,
    );
    expect(box(tester, 'one.flac').value, isFalse);
    await tap(tester, find.text('one.flac'));
    await tap(tester, button('Import 1 file'));
    await tap(tester, inDialog('Import 1 file'));
    expect(queue.imports.single.single.trackIds, [601]);
    await app.stop(tester);
  });

  testWidgets('unselects a file whose tracks the server replaces', (
    tester,
  ) async {
    await start(tester, MediaKind.artist);
    queue
      ..files = [song('one.flac')]
      ..evaluate = (sent) => song('one.flac', trackIds: const [502]);
    await open(tester);
    await tap(tester, find.text('one.flac'));

    await tap(tester, find.text('WEBDL-1080p'));
    await tap(tester, inDialog('Bluray-1080p'));

    expect(box(tester, 'one.flac').value, isFalse);
    expect(
      find.textContaining('The server chose something else'),
      findsOneWidget,
    );
    expect(find.text('2 · Closing'), findsOneWidget);
    expect(enabled(tester, 'Import selected files'), isFalse);
    await app.stop(tester);
  });

  testWidgets('takes no album or tracks to another artist', (tester) async {
    await start(tester, MediaKind.artist);
    queue.files = [song('one.flac')];
    await open(tester);
    await tap(tester, find.text('one.flac'));

    await tap(tester, find.text('Band'));
    await tap(tester, inDialog('Choir'));

    final sent = queue.reprocessed.single;
    expect(sent.matchedRef, module.ref(2));
    expect(sent.albumId, isNull);
    expect(sent.albumReleaseId, isNull);
    expect(sent.trackIds, isEmpty);
    expect(box(tester, 'one.flac').value, isFalse);
    expect(box(tester, 'one.flac').onChanged, isNull);
    expect(find.text('Choose an album to import this file.'), findsOneWidget);
    await tap(tester, find.text('Album'));
    expect(inDialog('This artist has no albums.'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('asks again for an album the server could not check', (
    tester,
  ) async {
    await start(tester, MediaKind.artist);
    queue
      ..files = [song('one.flac')]
      ..reprocessFailure = const Unreachable();
    await open(tester);

    await tap(tester, find.text('First · Album'));
    await tap(tester, inDialog('Second · EP'));

    expect(box(tester, 'one.flac').onChanged, isNull);
    expect(
      find.textContaining('The server has not confirmed this match.'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 30));
    expect(queue.reprocessed, hasLength(1), reason: 'not sent again by itself');

    await tap(tester, find.text('Second · EP'));
    await tap(
      tester,
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('Second · EP'),
      ),
    );
    expect(queue.reprocessed, hasLength(2));
    expect(queue.imports, isEmpty);
    await app.stop(tester);
  });

  testWidgets('does not import files the service refuses together', (
    tester,
  ) async {
    await start(tester, MediaKind.artist);
    queue
      ..files = [
        song('one.flac'),
        song('two.flac', trackIds: const [502]),
      ]
      ..refuses = (candidates) => candidates.length > 1;
    await open(tester);

    await tap(tester, button('Select all ready'));

    expect(
      find.textContaining('different releases of one album'),
      findsOneWidget,
    );
    expect(enabled(tester, 'Import 2 files'), isFalse);
    await tap(tester, find.text('two.flac'));
    expect(enabled(tester, 'Import 1 file'), isTrue);
    await app.stop(tester);
  });

  testWidgets('does not import music whose tracks cannot be listed', (
    tester,
  ) async {
    await start(tester, MediaKind.artist);
    queue
      ..files = [song('one.flac')]
      ..tracksFailure = const Unreachable();
    await open(tester);

    expect(find.textContaining('Tracks could not be loaded.'), findsOneWidget);
    expect(box(tester, 'one.flac').onChanged, isNull);

    queue.tracksFailure = null;
    await tap(tester, button('Try loading again'));
    expect(box(tester, 'one.flac').onChanged, isNotNull);
    await app.stop(tester);
  });

  testWidgets('warns of everything a book import deletes', (tester) async {
    await start(tester, MediaKind.author, size: const Size(360, 800));
    queue.files = [
      candidate('novel.epub', match: module.ref(1), bookId: 7),
      candidate('novel.mobi', match: module.ref(1), bookId: 7),
    ];
    await open(tester);

    expect(find.textContaining('of any format or edition'), findsOneWidget);
    expect(find.textContaining('from Calibre'), findsOneWidget);

    await tap(tester, find.text('novel.epub'));
    await tap(tester, find.text('novel.mobi'));
    await tap(tester, button('Import 2 files'));

    final view = tester.getRect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(SingleChildScrollView),
      ),
    );
    final warning = find.textContaining('Collection deletes every file each');
    final consequence = find.descendant(
      of: find.byType(AlertDialog),
      matching: warning,
    );
    final text = tester.widget<Text>(consequence).data!;
    const deleted =
        'Collection deletes every file each chosen book has, of any format or '
        'edition, for good unless it has a recycle bin. Calibre loses the '
        "book's formats.";
    expect(text, startsWith(deleted));
    expect(text, contains('past any recycle bin'));
    expect(text, contains('only one of them may be imported'));
    // What is deleted is in sight without scrolling.
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: consequence, matching: find.byType(RichText)),
    );
    final boxes = paragraph.getBoxesForSelection(
      const TextSelection(baseOffset: 0, extentOffset: deleted.length),
    );
    final top = paragraph.localToGlobal(Offset.zero).dy;
    expect(top, greaterThanOrEqualTo(view.top));
    expect(top + boxes.last.bottom, lessThanOrEqualTo(view.bottom));
    expect(find.textContaining('This book has files now'), findsWidgets);
    await tap(tester, inDialog('Cancel'));
    expect(queue.imports, isEmpty);
    await app.stop(tester);
  });

  testWidgets('imports a book once, after it is confirmed', (tester) async {
    await start(tester, MediaKind.author);
    queue.files = [candidate('novel.epub', match: module.ref(1))];
    await open(tester);
    expect(find.text('Choose a book to import this file.'), findsOneWidget);

    await tap(tester, find.text('None chosen'));
    expect(
      inDialog('This book has files now, which the import deletes.'),
      findsOneWidget,
    );
    await tap(tester, inDialog('Sequel'));

    expect(queue.reprocessed.single.bookId, 8);
    expect(find.textContaining('This book has files now'), findsNothing);
    await tap(tester, find.text('novel.epub'));
    await tap(tester, button('Import 1 file'));
    expect(queue.imports, isEmpty);
    await tap(tester, inDialog('Import 1 file'));
    await tester.pump(const Duration(seconds: 30));

    expect(queue.imports.single.single.bookId, 8);
    await app.stop(tester);
  });

  testWidgets('unselects a file for which the server picks another book', (
    tester,
  ) async {
    await start(tester, MediaKind.author);
    queue
      ..files = [candidate('novel.epub', match: module.ref(1), bookId: 8)]
      ..evaluate = (sent) =>
          candidate('novel.epub', match: sent.matchedRef, bookId: 7);
    await open(tester);
    await tap(tester, find.text('novel.epub'));

    await tap(tester, find.text('WEBDL-1080p'));
    await tap(tester, inDialog('Bluray-1080p'));

    expect(box(tester, 'novel.epub').value, isFalse);
    expect(
      find.textContaining('The server chose something else'),
      findsOneWidget,
    );
    expect(
      find.text('This book has files now, which the import deletes.'),
      findsOneWidget,
    );
    await app.stop(tester);
  });

  testWidgets('does not select a book the service cannot import', (
    tester,
  ) async {
    await start(tester, MediaKind.author);
    queue
      ..files = [candidate('novel.epub', match: module.ref(1), bookId: 7)]
      // No edition was given for it.
      ..refuses = (_) => true;
    await open(tester);

    expect(box(tester, 'novel.epub').onChanged, isNull);
    expect(
      find.textContaining('The server has not confirmed this match.'),
      findsOneWidget,
    );
    await app.stop(tester);
  });

  testWidgets('works with large text and labels its controls', (tester) async {
    final semantics = tester.ensureSemantics();
    await start(tester, MediaKind.artist, size: const Size(360, 700));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    queue.files = [song('a.very.long.release.name.01.flac')];
    await open(tester);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

    final tracks = find.text('1 · Opening (has a file)');
    await tester.scrollUntilVisible(
      tracks,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(tester, tracks);
    expect(find.text('Choose tracks'), findsOneWidget);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await tap(tester, find.byTooltip('Cancel'));
    final all = button('Select all ready');
    await tester.scrollUntilVisible(
      all,
      -100,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(tester, all);
    await tap(tester, button('Import 1 file'));
    expect(find.byType(AlertDialog), findsOneWidget);
    await tap(tester, inDialog('Cancel'));

    expect(tester.takeException(), isNull);
    expect(queue.reprocessed, isEmpty);
    semantics.dispose();
    await app.stop(tester);
  });
}

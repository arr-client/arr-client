library;

import 'dart:async';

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
        book(module.ref(7, MediaKind.book), 'Novel'),
        book(module.ref(8, MediaKind.book), 'Sequel'),
      ];
      module.films.bookFiles[7] = 2;
    }
  }

  Finder inConfirmation(String text) => find.descendant(
    of: find.byType(AlertDialog),
    matching: find.textContaining(text),
  );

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
    expect(find.textContaining('Importing deletes files'), findsOneWidget);
    expect(
      find.textContaining('with its lyrics and other extra files'),
      findsOneWidget,
    );
    expect(find.text('Band'), findsOneWidget);
    expect(find.text('First · Album'), findsOneWidget);
    expect(find.text('1 · Opening (has a file)'), findsOneWidget);
    expect(find.text('Languages'), findsOneWidget, reason: 'as the server');
    expect(find.text('Pressing 50 · CD · 2 tracks'), findsOneWidget);
    expect(find.textContaining('Not the release'), findsNothing);
    expect(
      find.textContaining(
        'After an import it may remove the whole download, files you did not '
        'choose included.',
      ),
      findsOneWidget,
    );

    await tap(tester, find.text('one.flac'));
    await tap(tester, button('Import 1 file'));

    expect(
      inConfirmation(
        'The server may then remove the whole download from the download '
        'client, with every file in it.',
      ),
      findsOneWidget,
    );
    expect(inConfirmation('you did not choose'), findsNothing);
    expect(
      inConfirmation('First · Album\nRelease: Pressing 50 · CD · 2 tracks\n'),
      findsOneWidget,
    );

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
    expect(inConfirmation('1 · Opening (has a file)'), findsOneWidget);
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
    expect(
      find.textContaining(
        'Do not import only one of them first: the server may then remove the '
        'whole download, the others with it.',
      ),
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

    expect(
      find.textContaining('The release and its tracks could not be loaded.'),
      findsOneWidget,
    );
    expect(box(tester, 'one.flac').onChanged, isNull);

    queue.tracksFailure = null;
    await tap(tester, button('Try loading again'));
    expect(box(tester, 'one.flac').onChanged, isNotNull);
    await app.stop(tester);
  });

  MediaFile held(int id, String path) => MediaFile(id: id, path: path, size: 1);

  void haveFiles(List<MediaFile> files) {
    queue.tracks[50] = const [
      ImportTrack(
        id: 501,
        title: 'Opening',
        number: '1',
        discNumber: 1,
        hasFile: true,
        fileId: 1,
      ),
      ImportTrack(
        id: 502,
        title: 'Closing',
        number: '2',
        discNumber: 1,
        hasFile: false,
      ),
    ];
    module.films.albumFiles[5] = files;
  }

  Future<void> importOne(WidgetTester tester) async {
    await tap(tester, find.text('one.flac'));
    await tap(tester, button('Import 1 file'));
    await tap(tester, inDialog('Import 1 file'));
    await tester.pump(const Duration(seconds: 3));
    await step(tester);
  }

  testWidgets('says plainly that an import deleted files and imported none', (
    tester,
  ) async {
    await start(tester, MediaKind.artist);
    haveFiles([held(1, '/music/Band/01.mp3'), held(2, '/music/Band/02.mp3')]);
    queue
      ..files = [song('one.flac')]
      ..afterImport = () =>
          module.films.albumFiles[5] = [held(2, '/music/Band/02.mp3')];
    await open(tester);

    await importOne(tester);

    expect(
      find.textContaining('Collection deleted 1 file and imported none.'),
      findsOneWidget,
    );
    expect(find.textContaining('Files were lost'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(
      find.textContaining('reports that the import finished'),
      findsNothing,
    );
    await app.stop(tester);
  });

  testWidgets('keeps the finished notice when a file replaced the file', (
    tester,
  ) async {
    await start(tester, MediaKind.artist);
    haveFiles([held(1, '/music/Band/01.mp3'), held(2, '/music/Band/02.mp3')]);
    queue
      ..files = [song('one.flac')]
      ..afterImport = () => module.films.albumFiles[5] = [
        held(3, '/music/Band/one.flac'),
        held(2, '/music/Band/02.mp3'),
      ];
    await open(tester);

    await importOne(tester);

    expect(find.textContaining('Files were lost'), findsNothing);
    expect(find.byIcon(Icons.error_outline), findsNothing);
    expect(
      find.textContaining('Collection reports that the import finished.'),
      findsOneWidget,
    );
    await app.stop(tester);
  });

  testWidgets('says when the files could not be compared', (tester) async {
    await start(tester, MediaKind.artist);
    haveFiles([held(1, '/music/Band/01.mp3')]);
    queue
      ..files = [song('one.flac')]
      ..afterImport = () => module.films.albumFiles[5] = [];
    await open(tester);
    module.films.filesFailure = const Unreachable();

    await importOne(tester);

    expect(find.textContaining('Files were lost'), findsNothing);
    expect(
      find.textContaining('not known whether any were lost'),
      findsOneWidget,
    );
    await app.stop(tester);
  });

  testWidgets('says how many files an import deleted and how many it put in', (
    tester,
  ) async {
    await start(tester, MediaKind.artist);
    haveFiles([held(1, '/music/Band/01.mp3'), held(2, '/music/Band/02.mp3')]);
    queue
      ..files = [song('one.flac')]
      ..afterImport = () =>
          module.films.albumFiles[5] = [held(3, '/music/Band/one.flac')];
    await open(tester);

    await importOne(tester);

    expect(
      find.textContaining('Collection deleted 2 files and imported 1 file.'),
      findsOneWidget,
    );
    expect(find.textContaining('Files were lost'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('says when only the read after the import failed', (
    tester,
  ) async {
    await start(tester, MediaKind.artist);
    haveFiles([held(1, '/music/Band/01.mp3')]);
    queue
      ..files = [song('one.flac')]
      ..afterImport = () => module.films.filesFailure = const Unreachable();
    await open(tester);

    await importOne(tester);

    expect(find.textContaining('Files were lost'), findsNothing);
    expect(
      find.textContaining('Collection reports that the import finished.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('not known whether any were lost'),
      findsOneWidget,
    );
    await app.stop(tester);
  });

  testWidgets('does not say files were lost when the album had none', (
    tester,
  ) async {
    await start(tester, MediaKind.artist);
    haveFiles([]);
    queue
      ..files = [song('one.flac')]
      ..afterImport = () =>
          module.films.albumFiles[5] = [held(3, '/music/Band/one.flac')];
    await open(tester);

    await importOne(tester);

    expect(find.textContaining('Files were lost'), findsNothing);
    expect(find.textContaining('not known whether'), findsNothing);
    expect(
      find.textContaining('Collection reports that the import finished.'),
      findsOneWidget,
    );
    await app.stop(tester);
  });

  for (final scale in [2.0, 3.0]) {
    testWidgets('shows the loss card whole at 320 dp and $scale times text', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await start(tester, MediaKind.artist, size: const Size(320, 6000));
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      haveFiles([held(1, '/music/Band/01.mp3'), held(2, '/music/Band/02.mp3')]);
      queue
        ..files = [song('one.flac')]
        ..afterImport = () =>
            module.films.albumFiles[5] = [held(2, '/music/Band/02.mp3')];
      await open(tester);

      Future<void> reveal(Finder finder) => tester.scrollUntilVisible(
        finder,
        200,
        scrollable: find.byType(Scrollable).first,
      );

      await reveal(find.text('one.flac'));
      await tap(tester, find.text('one.flac'));
      await reveal(button('Import 1 file'));
      await tap(tester, button('Import 1 file'));
      await tester.drag(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(Scrollable),
            )
            .first,
        const Offset(0, -20000),
      );
      await step(tester);
      await tap(tester, inDialog('Import 1 file'));
      await tester.pump(const Duration(seconds: 3));
      await step(tester);

      final card = find.textContaining('Files were lost', skipOffstage: false);
      await tester.ensureVisible(card);
      await step(tester);
      expect(card, findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(tester.takeException(), isNull);
      final box = tester.getRect(card);
      expect(box.left, greaterThanOrEqualTo(0));
      expect(box.right, lessThanOrEqualTo(320));
      semantics.dispose();
      await app.stop(tester);
    });
  }

  testWidgets('warns of a file name the album already has', (tester) async {
    await start(tester, MediaKind.artist);
    haveFiles([
      held(1, '/music/Band/one.flac'),
      held(2, '/music/Band/Two.FLAC'),
    ]);
    queue.files = [
      song('one.flac'),
      song('two.flac', trackIds: const [502]),
    ];
    await open(tester);
    await tap(tester, find.text('one.flac'));
    await tap(tester, find.text('two.flac'));

    await tap(tester, button('Import 2 files'));

    expect(
      inConfirmation('1 file is matched to a track that already has a file'),
      findsOneWidget,
    );
    expect(
      inConfirmation(
        'This file has the name of a file this album already has: two.flac.',
      ),
      findsOneWidget,
    );
    expect(
      inConfirmation('may fail to import it after it deleted'),
      findsOneWidget,
    );
    await app.stop(tester);
  });

  testWidgets('does not warn of a name only the replaced file has', (
    tester,
  ) async {
    await start(tester, MediaKind.artist);
    haveFiles([held(1, '/music/Band/one.flac')]);
    queue.files = [song('one.flac')];
    await open(tester);
    await tap(tester, find.text('one.flac'));

    await tap(tester, button('Import 1 file'));

    expect(
      inConfirmation('is matched to a track that already has a file'),
      findsOneWidget,
    );
    expect(inConfirmation('already has:'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('says plainly that a book import deleted files', (tester) async {
    await start(tester, MediaKind.author);
    queue
      ..files = [candidate('novel.epub', match: module.ref(1))]
      ..afterImport = () => module.films.bookFiles[7] = 0;
    await open(tester);
    await tap(tester, find.text('None chosen'));
    await tap(tester, inDialog('Novel'));
    await tap(tester, find.text('novel.epub'));
    await tap(tester, button('Import 1 file'));
    await tap(tester, inDialog('Import 1 file'));
    await tester.pump(const Duration(seconds: 3));
    await step(tester);

    expect(
      find.textContaining('Collection deleted 2 files and imported none.'),
      findsOneWidget,
    );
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
        "book's formats. Their extra files go too.";
    expect(text, startsWith(deleted));
    expect(text, contains('past any recycle bin'));
    expect(text, contains('only one of them may be imported'));
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: consequence, matching: find.byType(RichText)),
    );
    final boxes = paragraph.getBoxesForSelection(
      const TextSelection(baseOffset: 0, extentOffset: deleted.length),
    );
    final top = paragraph.localToGlobal(Offset.zero).dy;
    expect(top, greaterThanOrEqualTo(view.top));
    expect(top + boxes.last.bottom, lessThanOrEqualTo(view.bottom));
    const removal =
        '$deleted\n\nThe server may then remove the whole download from the '
        'download client, with every file in it.';
    expect(text, startsWith(removal));
    final removalBoxes = paragraph.getBoxesForSelection(
      const TextSelection(baseOffset: 0, extentOffset: removal.length),
    );
    expect(top + removalBoxes.last.bottom, lessThanOrEqualTo(view.bottom));
    expect(
      inConfirmation('Novel\nThis book has 2 files now, which'),
      findsNWidgets(2),
    );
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
    await tap(tester, inDialog('Sequel'));

    expect(queue.reprocessed.single.bookId, 8);
    expect(find.textContaining('which the import deletes'), findsNothing);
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
      find.text('This book has 2 files now, which the import deletes.'),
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
      ..refuses = (_) => true;
    await open(tester);

    expect(box(tester, 'novel.epub').onChanged, isNull);
    expect(
      find.textContaining('The server has not confirmed this match.'),
      findsOneWidget,
    );
    await app.stop(tester);
  });

  testWidgets('says that files not chosen may go with the download', (
    tester,
  ) async {
    await start(tester, MediaKind.artist, size: const Size(360, 800));
    queue.files = [
      song('one.flac'),
      song('two.flac', trackIds: const [502]),
      song('three.flac', trackIds: const [502]),
    ];
    await open(tester);
    await tap(tester, find.text('one.flac'));
    await tap(tester, button('Import 1 file'));

    const unchosen =
        '2 files you did not choose may be deleted too: the server may remove '
        'the whole download.';
    final consequence = inConfirmation(unchosen);
    final text = tester.widget<Text>(consequence).data!;
    final end = text.indexOf(unchosen) + unchosen.length;
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: consequence, matching: find.byType(RichText)),
    );
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: end),
    );
    final view = tester.getRect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(SingleChildScrollView),
      ),
    );
    expect(
      paragraph.localToGlobal(Offset.zero).dy + boxes.last.bottom,
      lessThanOrEqualTo(view.bottom),
    );
    expect(queue.imports, isEmpty);
    await app.stop(tester);
  });

  testWidgets('warns of files two choices of which share a track', (
    tester,
  ) async {
    await start(tester, MediaKind.artist);
    queue.files = [
      song('one.flac'),
      song('same.flac'),
      song('two.flac', trackIds: const [502]),
    ];
    await open(tester);

    await tap(tester, find.text('one.flac'));
    await tap(tester, find.text('two.flac'));
    await tap(tester, button('Import 2 files'));
    expect(inConfirmation('Some share a track'), findsNothing);
    await tap(tester, inDialog('Cancel'));

    await tap(tester, find.text('same.flac'));
    await tap(tester, button('Import 3 files'));
    expect(
      inConfirmation('Some share a track: only one of them may be imported.'),
      findsOneWidget,
    );
    await app.stop(tester);
  });

  testWidgets('unselects a file for which other tracks are chosen', (
    tester,
  ) async {
    await start(tester, MediaKind.artist);
    queue.files = [song('one.flac')];
    await open(tester);
    await tap(tester, find.text('one.flac'));

    await tap(tester, find.text('Tracks'));
    await tap(tester, inDialog('1 · Opening'));
    await tap(tester, inDialog('2 · Closing'));
    await tap(tester, inDialog('Use selection'));

    expect(box(tester, 'one.flac').value, isFalse);
    expect(queue.reprocessed, isEmpty);
    await app.stop(tester);
  });

  testWidgets('says when the release is not the monitored one', (tester) async {
    await start(tester, MediaKind.artist);
    queue
      ..files = [
        song('one.flac', release: 60, trackIds: const [601]),
      ]
      ..unmonitored.add(60);
    await open(tester);
    const note = 'Not the release the album is monitored for.';

    expect(find.text('Pressing 60 · CD · 1 track · deluxe'), findsOneWidget);
    expect(find.textContaining(note), findsOneWidget);

    await tap(tester, find.text('one.flac'));
    await tap(tester, button('Import 1 file'));
    expect(
      inConfirmation('Release: Pressing 60 · CD · 1 track · deluxe\n$note'),
      findsOneWidget,
    );
    await app.stop(tester);
  });

  ImportTrack renamed(String title) => ImportTrack(
    id: 501,
    title: title,
    number: '1',
    discNumber: 1,
    hasFile: false,
  );

  testWidgets('reads the release again with the files', (tester) async {
    await start(tester, MediaKind.artist);
    queue.files = [song('one.flac')];
    await open(tester);
    expect(find.text('1 · Opening (has a file)'), findsOneWidget);

    queue.tracks[50] = [renamed('Renamed')];
    await tap(tester, find.byTooltip('Reload the files'));

    expect(find.text('1 · Renamed'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('drops a release read that began before a reload', (
    tester,
  ) async {
    await start(tester, MediaKind.artist);
    final gate = Completer<void>();
    queue
      ..files = [song('one.flac')]
      ..releaseGate = gate;
    await open(tester);

    queue
      ..releaseGate = null
      ..tracks[50] = [renamed('Renamed')];
    await tap(tester, find.byTooltip('Reload the files'));
    expect(find.text('1 · Renamed'), findsOneWidget);
    gate.complete();
    await step(tester);

    expect(find.text('1 · Renamed'), findsOneWidget);
    expect(find.text('1 · Opening (has a file)'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('counts a book\'s files again with the files', (tester) async {
    await start(tester, MediaKind.author);
    queue.files = [candidate('novel.epub', match: module.ref(1), bookId: 7)];
    await open(tester);

    module.films.bookFiles[7] = 1;
    await tap(tester, find.byTooltip('Reload the files'));

    expect(
      find.text('This book has 1 file now, which the import deletes.'),
      findsOneWidget,
    );
    await app.stop(tester);
  });

  testWidgets('drops a count of a book\'s files that began before a reload', (
    tester,
  ) async {
    await start(tester, MediaKind.author);
    final gate = Completer<void>();
    module.films
      ..bookFiles[7] = 0
      ..filesGate = gate;
    queue.files = [candidate('novel.epub', match: module.ref(1), bookId: 7)];
    await open(tester);

    module.films
      ..filesGate = null
      ..bookFiles[7] = 2;
    await tap(tester, find.byTooltip('Reload the files'));
    const note = 'This book has 2 files now, which the import deletes.';
    expect(find.text(note), findsOneWidget);
    gate.complete();
    await step(tester);

    expect(find.text(note), findsOneWidget);
    await tap(tester, find.text('novel.epub'));
    await tap(tester, button('Import 1 file'));
    expect(inConfirmation(note), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('does not import a book whose files cannot be read', (
    tester,
  ) async {
    await start(tester, MediaKind.author);
    module.films.filesFailure = const Unreachable();
    queue.files = [candidate('novel.epub', match: module.ref(1), bookId: 7)];
    await open(tester);

    expect(
      find.textContaining('The book\'s files could not be loaded.'),
      findsOneWidget,
    );
    expect(box(tester, 'novel.epub').onChanged, isNull);

    module.films.filesFailure = null;
    await tap(tester, button('Try loading again'));
    expect(box(tester, 'novel.epub').onChanged, isNotNull);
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

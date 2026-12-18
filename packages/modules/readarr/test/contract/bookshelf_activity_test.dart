import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readarr/src/adapters/files.dart';
import 'package:readarr/src/api/readarr_api.dart';
import 'package:readarr/src/models/file_previews.dart';

import 'support.dart';

List<Map<String, Object?>> _list(String name) =>
    records(name, bookshelfVersion);

Map<String, Object?> _one(String name) => record(name, bookshelfVersion);

List<Map<String, Object?>> _pageOf(String name) =>
    (_one(name)['records']! as List<Object?>).cast<Map<String, Object?>>();

String _text(String name) =>
    File('test/fixtures/$bookshelfVersion/$name.json').readAsStringSync();

Harness _bookshelf() {
  final harness = Harness();
  harness.server
    ..queue.clear()
    ..queue.addAll(_pageOf('activity_queue'))
    ..history.clear()
    ..history.addAll(_pageOf('activity_history'))
    ..historySince.clear()
    ..historySince.addAll(_list('activity_history_since'))
    ..blocklist.clear()
    ..blocklist.addAll(_pageOf('activity_blocklist'))
    ..wantedMissing.clear()
    ..wantedMissing.addAll(_pageOf('overview_wanted_missing'))
    ..wantedCutoff.clear()
    ..bookFiles.clear()
    ..bookFiles.addAll(_list('bookfile_author_1'))
    ..manualImport = _list('activity_manualimport')
    ..reprocessed = _list('activity_manualimport_reprocess')
    ..retagPreview = _list('retag_preview_author')
    ..renamePreview = _list('rename_preview_author')
    ..overrides['release'] = FakeReadarr.body(_text('manage_releases_book'));
  harness.server.rootFolders.first['path'] = '/redacted';
  return harness;
}

QueueItem _item(String downloadId) => QueueItem(
  id: 1,
  title: 'download',
  status: QueueStatus.completed,
  trackedState: TrackedState.importBlocked,
  severity: QueueSeverity.warning,
  progress: 1,
  sizeLeft: 0,
  protocol: DownloadProtocol.torrent,
  downloadId: downloadId,
);

void main() {
  test('a download Bookshelf could not import awaits help', () async {
    final raw = _pageOf('activity_queue').single;

    final items = await ok(_bookshelf().queue.queue());

    final item = items.single;
    expect(item.id, raw['id']);
    expect(item.itemRef, bookRef(12));
    expect(item.parent, authorRef(1));
    expect(item.trackedState, TrackedState.importBlocked);
    expect(item.status, QueueStatus.completed);
    expect(item.needsManualImport, isTrue);
    expect(item.downloadId, raw['downloadId']);
    expect(item.quality?.name, 'EPUB');
  });

  test('lists the files of a download and takes a corrected match', () async {
    final harness = _bookshelf();
    final downloadId = _list('activity_manualimport').single['downloadId']!;

    final candidate = (await ok(
      harness.queue.importCandidates(_item('$downloadId')),
    )).single;

    expect(candidate.matchedRef, isNull);
    expect(candidate.rejections, isNotEmpty);
    expect(candidate.quality?.name, 'EPUB');
    final corrected = ManualImportCandidate(
      path: candidate.path,
      size: candidate.size,
      rawJson: candidate.rawJson,
      downloadId: candidate.downloadId,
      matchedRef: authorRef(1),
      bookId: 12,
      quality: candidate.quality,
      selected: true,
    );
    final answer = (await ok(harness.queue.reprocess([corrected]))).single;
    expect(answer.matchedRef, authorRef(1));
    expect(answer.bookId, 12);
    expect(harness.queue.canImport([answer]), isTrue);
  });

  test('reads its history with the kinds Bookshelf records', () async {
    final harness = _bookshelf();

    final page = await ok(harness.history.history());

    expect(page.items.map((event) => event.id), [
      for (final r in _pageOf('activity_history')) r['id'],
    ]);
    expect(page.items.map((event) => event.eventType.name).toSet(), {
      'grabbed',
      'failed',
      'importIncomplete',
    });
    expect(page.items.map((event) => event.itemRef), everyElement(bookRef(12)));
  });

  test('reads what happened since a time', () async {
    final harness = _bookshelf();

    final events = await ok(
      harness.history.eventsSince(DateTime.utc(2026, 12, 9, 8)),
    );

    expect(events, hasLength(_list('activity_history_since').length));
    expect(events.map((event) => event.eventType.name), contains('deleted'));
  });

  test('reads its blocklist', () async {
    final page = await ok(_bookshelf().history.blocklist());

    expect(page.items, hasLength(_pageOf('activity_blocklist').length));
    expect(
      page.items.map((entry) => entry.protocol),
      everyElement(DownloadProtocol.torrent),
    );
    expect(page.items.map((entry) => entry.reason), everyElement(isNotNull));
  });

  test('lists the books it is missing', () async {
    final page = await ok(_bookshelf().wanted.missing());

    expect(page.items, hasLength(_pageOf('overview_wanted_missing').length));
    expect(page.items.single.ref, bookRef(7));
    expect(page.total, _one('overview_wanted_missing')['totalRecords']);
    expect((await ok(_bookshelf().wanted.cutoffUnmet())).items, isEmpty);
  });

  test('lists the releases of a book with why each is refused', () async {
    final releases = await ok(_bookshelf().releases.releases(book(12)));

    expect(releases, hasLength(_list('manage_releases_book').length));
    expect(
      releases.map((release) => release.indexer),
      everyElement(isNotEmpty),
    );
    expect(
      releases.map((release) => release.downloadAllowed),
      everyElement(isFalse),
    );
    expect(
      releases.map((release) => release.rejections),
      everyElement(isNotEmpty),
    );
  });

  test('previews a rename and a retag by the book of each file', () async {
    final harness = _bookshelf();
    final files = ReadarrFiles(ReadarrApi(harness.context));

    final renames = await ok(files.preview(FileJob.rename, authorRef(1)));
    final retags = await ok(files.preview(FileJob.retag, authorRef(1)));

    expect(renames.map((item) => item.fileId), [12, 13]);
    expect(renames.first, isA<RenameItem>());
    expect(retags.single, isA<RetagItem>());
    expect((retags.single as RetagItem).changes, isNotEmpty);
    expect(harness.server.writes, isEmpty);
  });

  test('starts a rescan of an author and reads it back', () async {
    final harness = _bookshelf();
    harness.server.writeAnswers['command'] = FakeReadarr.body(
      _text('manage_command_rescan'),
      status: 201,
      write: true,
    );

    final started = await ok(harness.commands.rescan(author(1)));

    expect(started.id, _one('manage_command_rescan')['id']);
    final sent =
        sentBody(harness.server.writes.single)! as Map<String, Object?>;
    expect(sent['name'], 'RescanFolders');
    expect(sent['authorIds'], [1]);
    expect(sent['addNewAuthors'], false);
  });
}

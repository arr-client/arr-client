import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Harness _with(List<String> entries) {
  final harness = Harness();
  final recorded = harness.server.queue.singleWhere(
    (record) => record['trackedDownloadState'] == 'downloading',
  );
  harness.server.queue
    ..clear()
    ..addAll([
      for (final (index, entry) in entries.indexed)
        {
          ...recorded,
          'id': index + 1,
          ...switch (entry) {
            'healthy' => {'status': 'downloading', 'errorMessage': null},
            'importFailed' => {
              'status': 'completed',
              'trackedDownloadState': 'importFailed',
              'trackedDownloadStatus': 'warning',
            },
            'imported' => {
              'status': 'completed',
              'trackedDownloadState': 'imported',
              'errorMessage': null,
            },
            _ => <String, Object?>{},
          },
        },
    ]);
  return harness;
}

Future<(ItemState, ItemState)> _states(Harness harness) async {
  final authors = await ok(harness.library.list());
  final books = await ok(harness.library.children(authorRef(1)));
  return (
    authors.singleWhere((item) => item.ref == authorRef(1)).state,
    books.singleWhere((item) => item.ref == bookRef(19)).state,
  );
}

void main() {
  test('a healthy transfer reads Downloading', () async {
    expect(await _states(_with(['healthy'])), (
      ItemState.downloading,
      ItemState.downloading,
    ));
  });

  for (final entry in ['stalled', 'importFailed']) {
    test('a $entry download reads Needs attention everywhere', () async {
      final harness = _with([entry]);

      expect(await _states(harness), (
        ItemState.needsAttention,
        ItemState.needsAttention,
      ));
      expect(
        (await ok(harness.library.item(authorRef(1)))).state,
        ItemState.needsAttention,
      );
      expect(
        (await ok(harness.library.item(bookRef(19)))).state,
        ItemState.needsAttention,
      );
      final wanted = await ok(harness.wanted.missing());
      expect(
        wanted.items.singleWhere((item) => item.ref == bookRef(19)).state,
        ItemState.needsAttention,
      );
      final saved = await ok(harness.library.cachedItem(bookRef(19)));
      expect(saved!.value.state, ItemState.needsAttention);
    });
  }

  test('a transfer beside a blocked entry reads Downloading', () async {
    expect(await _states(_with(['importFailed', 'healthy'])), (
      ItemState.downloading,
      ItemState.downloading,
    ));
  });

  test('an entry that needs nothing changes nothing', () async {
    expect(await _states(_with(['imported'])), await _states(_with([])));
  });
}

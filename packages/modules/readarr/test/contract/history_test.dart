import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readarr/src/adapters/activity.dart';
import 'package:readarr/src/api/readarr_api.dart';

import 'support.dart';

Map<String, Object?> _event(String type) =>
    pageRecords('activity_history')
        .firstWhere((record) => record['eventType'] == type);

Future<Map<int, HistoryEvent>> _history(
  Harness harness, {
  MediaTarget? target,
}) async => {
  for (final event in (await ok(harness.history.history(target: target))).items)
    event.id: event,
};

void main() {
  group('history', () {
    test('one page of everything, newest first', () async {
      final harness = Harness();

      final page = await ok(harness.history.history());

      final request = harness.server.requests.single;
      expect(request.path, 'api/v1/history');
      expect(request.query['page'], ['1']);
      expect(request.query['sortKey'], ['date']);
      expect(request.query['sortDirection'], ['descending']);
      expect(page.page, 1);
      expect(page.hasMore, isFalse);
      expect(page.items.map((event) => event.id), [
        for (final r in pageRecords('activity_history')) r['id'],
      ]);
    });

    for (final (word, type) in [
      ('grabbed', HistoryEventType.grabbed),
      ('bookFileImported', HistoryEventType.imported),
      ('downloadFailed', HistoryEventType.failed),
    ]) {
      test('$word is ${type.name}', () async {
        final raw = _event(word);

        final event = (await _history(Harness()))[raw['id']]!;

        expect(event.eventType, type);
        expect(event.itemRef, bookRef(raw['bookId']! as int));
        expect(event.date, DateTime.parse(raw['date']! as String));
        expect(event.sourceTitle, raw['sourceTitle']);
        expect(event.downloadId, raw['downloadId']);
      });
    }

    for (final (word, type) in [
      ('bookFileDeleted', HistoryEventType.deleted),
      ('bookFileRenamed', HistoryEventType.renamed),
      ('bookImportIncomplete', HistoryEventType.importIncomplete),
      ('bookFileRetagged', HistoryEventType.retagged),
      ('downloadImported', HistoryEventType.downloadImported),
    ]) {
      test('$word is ${type.name}', () async {
        final harness = Harness();
        final raw = harness.server.history.first..['eventType'] = word;

        final event = (await _history(harness))[raw['id']]!;

        expect(event.eventType, type);
      });
    }

    test('keeps no address of an indexer', () async {
      final harness = Harness();
      final id = _event('grabbed')['id']! as int;
      byId(harness.server.history, id)['data'] = {
        'indexer': 'Example',
        'downloadUrl': 'https://indexer.example/get?apikey=SECRET',
        'nzbInfoUrl': 'https://indexer.example/info/1',
      };

      final event = (await _history(harness))[id]!;

      expect(event.details, {'indexer': 'Example'});
    });

    test('of a book', () async {
      final harness = Harness();

      final events = await _history(harness, target: book(19));

      final request = harness.server.requests.single;
      expect(request.path, 'api/v1/history');
      expect(request.query['bookId'], ['19']);
      expect(events.keys, [
        for (final r in pageRecords('activity_history'))
          if (r['bookId'] == 19) r['id'],
      ]);
    });

    test('of an author, whole, as the first page', () async {
      final harness = Harness();

      final page = await ok(harness.history.history(target: author()));
      final next = await ok(harness.history.history(target: author(), page: 2));

      expect(harness.asked, [
        line(HttpMethod.get, 'book'),
        line(HttpMethod.get, 'history/author'),
      ]);
      expect(harness.server.requests.last.query, {
        'authorId': ['1'],
        ..._embedded,
      });
      expect(page.items, hasLength(harness.server.history.length));
      expect(page.hasMore, isFalse);
      expect(next.items, isEmpty);
    });

    test('names the author and book, with the cover', () async {
      for (final (target, path) in [
        (null, 'history'),
        (book(19), 'history'),
        (author(), 'history/author'),
      ]) {
        final harness = Harness();
        final raw = pageRecords('activity_history')
            .firstWhere((record) => record['bookId'] == 19);

        final event = (await _history(harness, target: target))[raw['id']]!;

        expect(event.seriesTitle, _subject(raw), reason: '$target');
        expect(event.images.single.type, MediaImageType.cover);
        final request = harness.server.requests.last;
        expect(request.path, 'api/v1/$path');
        expect(request.query['includeAuthor'], ['true']);
        expect(request.query['includeBook'], ['true']);
      }
    });

    test('on the author page asks for no books', () async {
      final harness = Harness();

      final page = await ok(
        ReadarrHistoryAdapter(ReadarrApi(harness.context))
            .pageHistory(authorRef(1)),
      );

      expect(harness.asked, [line(HttpMethod.get, 'history/author')]);
      expect(page.items, hasLength(harness.server.history.length));
    });

    test('of an author comes from the server without the books', () {
      for (final version in [recordedVersion, bookshelfVersion]) {
        final recorded = records('activity_history_author_embedded', version);

        expect(recorded.single, contains('author'));
        expect(recorded.single, isNot(contains('book')));
        expect(recorded.single['eventType'], 'bookFileRetagged');
      }
    });

    test('of an author whose books cannot be read still shows', () async {
      final harness = Harness();
      harness.server.overrides['book'] = FakeReadarr.body('', status: 500);

      final events = await _history(harness, target: author());

      expect(events, hasLength(harness.server.history.length));
      expect(events.values.map((event) => event.seriesTitle).toSet(), {null});
    });

    test('is of authors and books only', () async {
      final harness = Harness();

      await expectProgrammingError(
        () => harness.history.history(target: movie),
      );

      expect(harness.server.requests, isEmpty);
    });
  });

  test('marks a grab as failed', () async {
    final harness = Harness();
    final id = _event('grabbed')['id']! as int;

    await ok(harness.history.markFailed(id));

    expect(harness.asked, [line(HttpMethod.post, 'history/failed/$id')]);
  });

  for (final MapEntry(key: cause, value: (answer, expected))
      in writeFailures.entries) {
    test('$cause is reported and marking is sent once', () async {
      final harness = Harness()..server.writeAnswer = answer;

      final failure = await failureOf(harness.history.markFailed(1));

      expect(failure.runtimeType, expected);
      expect(harness.server.requests, hasLength(1));
    });
  }

  group('events since', () {
    test('asks since the server time given, newest first', () async {
      final harness = Harness();
      final since = DateTime.parse(_event('downloadFailed')['date']! as String);

      final events = await ok(harness.history.eventsSince(since));

      expect(harness.asked, [line(HttpMethod.get, 'history/since')]);
      final query = harness.server.requests.single.query;
      expect(DateTime.parse(query['date']!.single), since);
      expect(query.containsKey('eventType'), isFalse);
      expect(query['includeAuthor'], ['true']);
      expect(query['includeBook'], ['true']);
      expect(events.first.seriesTitle, contains(' - '));
      final expected = records('activity_history_since')
          .where((r) => !DateTime.parse(r['date']! as String).isBefore(since))
          .map((r) => r['id']);
      expect(events.map((event) => event.id), unorderedEquals(expected));
      for (var i = 1; i < events.length; i++) {
        expect(events[i].date.isAfter(events[i - 1].date), isFalse);
      }
      expect(
        events.map((event) => event.eventType),
        containsAll([HistoryEventType.failed, HistoryEventType.imported]),
      );
    });
  });

  group('blocklist', () {
    test('one page, newest first', () async {
      final harness = Harness();
      final raw = pageRecords('activity_blocklist').single;

      final page = await ok(harness.history.blocklist());

      final request = harness.server.requests.first;
      expect(request.path, 'api/v1/blocklist');
      expect(request.query['page'], ['1']);
      expect(request.query['sortKey'], ['date']);
      expect(request.query['sortDirection'], ['descending']);
      expect(page.hasMore, isFalse);
      final entry = page.items.single;
      expect(entry.id, raw['id']);
      expect(entry.sourceTitle, raw['sourceTitle']);
      expect(entry.date, DateTime.parse(raw['date']! as String));
      expect(entry.quality?.name, 'EPUB');
      expect(entry.reason, raw['message']);
      expect(entry.itemRef, bookRef(19));
    });

    test('an entry of several books names the author', () async {
      final harness = Harness();
      harness.server.blocklist.single['bookIds'] = [8, 19];

      final entry = (await ok(harness.history.blocklist())).items.single;

      expect(entry.itemRef, authorRef(1));
    });

    test('removes one entry', () async {
      final harness = Harness();

      await ok(harness.history.unblock([3]));

      expect(harness.asked, [line(HttpMethod.delete, 'blocklist/3')]);
    });

    test('removes several entries at once', () async {
      final harness = Harness();

      await ok(harness.history.unblock([3, 4]));

      expect(harness.asked, [line(HttpMethod.delete, 'blocklist/bulk')]);
      expect(sentBody(harness.server.writes.single), {
        'ids': [3, 4],
      });
    });

    test('of no entries sends nothing', () async {
      final harness = Harness();

      await ok(harness.history.unblock([]));

      expect(harness.server.requests, isEmpty);
    });

    test('names the author and book, with the cover', () async {
      final harness = Harness();

      final entry = (await ok(harness.history.blocklist())).items.single;

      final raw = byId(records('book_author_1'), 19);
      expect(entry.seriesTitle, '${_authorName()} - ${raw['title']}');
      expect(entry.subjectKind, MediaKind.book);
      expect(
        entry.images.single.instancePath,
        startsWith('api/v1/mediacover/book/19/'),
      );
      expect(harness.server.requests.last.query, {
        'bookIds': ['19'],
      });
    });

    test('names the other books when one of them is gone', () async {
      final harness = Harness();
      final first = harness.server.blocklist.single;
      harness.server.blocklist.add({
        ...first,
        'id': 2,
        'bookIds': [999],
      });

      final entries = (await ok(harness.history.blocklist())).items;

      expect(entries.first.subjectKind, MediaKind.book);
      expect(entries.first.seriesTitle, contains(' - '));
      expect(entries.last.subjectKind, MediaKind.author);
      expect(entries.last.seriesTitle, _authorName());
      expect(entries.last.images, isEmpty);
    });

    test('keeps the author when the books cannot be read', () async {
      final harness = Harness();
      harness.server.overrides['book'] = const Err(HttpError(Unreachable()));

      final entry = (await ok(harness.history.blocklist())).items.single;

      expect(entry.seriesTitle, _authorName());
      expect(entry.subjectKind, MediaKind.author);
    });
  });
}

const _embedded = {
  'includeAuthor': ['true'],
  'includeBook': ['true'],
};

String _authorName() =>
    (pageRecords('activity_blocklist').single['author']!
            as Map<String, Object?>)['authorName']!
        as String;

String _subject(Map<String, Object?> raw) =>
    '${(raw['author']! as Map<String, Object?>)['authorName']} - '
    '${(raw['book']! as Map<String, Object?>)['title']}';

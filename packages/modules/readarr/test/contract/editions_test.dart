import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readarr/src/adapters/book_editor.dart';
import 'package:readarr/src/api/readarr_api.dart';

import 'support.dart';

(Harness, ReadarrBookEditor) _editor() {
  final harness = Harness()..server.holdAudioBooks();
  return (harness, ReadarrBookEditor(ReadarrApi(harness.context)));
}

Map<String, Object?> _book(Harness harness, [int id = 15]) =>
    byId(harness.server.books, id);

int _authorOfBook(Harness harness) => _book(harness)['authorId']! as int;

ServiceResult<void> _choose(
  ReadarrBookEditor editor, {
  int editionId = 23,
  int? currentId = 24,
  bool switched = true,
  bool switchesEditions = true,
}) => editor.setEdition(
  bookRef(15),
  editionId: editionId,
  currentId: currentId,
  switched: switched,
  switchesEditions: switchesEditions,
);

void _scanning(Harness harness, {String status = 'started'}) {
  final id = _authorOfBook(harness);
  final author = byId(harness.server.authors, id);
  author['addOptions'] = <String, Object?>{'monitor': 'all'};
  harness.server.commands = [
    {
      'name': 'RefreshAuthor',
      'status': status,
      'body': {'authorId': id},
    },
  ];
}

Future<MediaFile> _file(Harness harness, int id) async =>
    (await ok(harness.library.files(bookRef(15))))
        .singleWhere((file) => file.id == id);

void main() {
  test('a book carries its editions and the switch setting', () async {
    final harness = Harness()..server.holdAudioBooks();
    final recorded = byId(harness.server.editions[15]!, 23);

    final book = await ok(harness.library.item(bookRef(15))) as Book;

    expect(book.switchesEditions, isTrue);
    expect(book.editions.map((edition) => edition.id), [23, 24, 25]);
    final edition = book.editions.first;
    expect(edition.foreignId, recorded['foreignEditionId']);
    expect(edition.format, recorded['format']);
    expect(edition.language, 'eng');
    expect(edition.publisher, recorded['publisher']);
    expect(edition.isbn, recorded['isbn13']);
    expect(edition.asin, recorded['asin']);
    expect(edition.pageCount, 305);
    expect(edition.disambiguation, isNull);
    expect(book.editions.last.language, isNull);
  });

  group('choosing an edition', () {
    test('sends the book as read with only the choice changed', () async {
      final (harness, editor) = _editor();

      await ok(_choose(editor, switchesEditions: false));

      final write = harness.server.writes.single;
      expect(write.method, HttpMethod.put);
      expect(write.path, 'api/v1/book/15');
      final author = byId(harness.server.authors, _authorOfBook(harness));
      expect(
        sentBody(write),
        jsonDecode(
          jsonEncode({
            ..._book(harness),
            'author': author,
            'anyEditionOk': false,
            'editions': [
              for (final edition in harness.server.editions[15]!)
                {...edition, 'monitored': edition['id'] == 23},
            ],
          }),
        ),
      );
    });

    for (final (name, choose)
        in <(String, ServiceResult<void> Function(ReadarrBookEditor))>[
          ('another edition is in use', (e) => _choose(e, currentId: 25)),
          ('the switch changed', (e) => _choose(e, switched: false)),
          ('the edition is not listed', (e) => _choose(e, editionId: 99)),
        ]) {
      test('sends nothing when $name', () async {
        final (harness, editor) = _editor();

        expect(await failureOf(choose(editor)), isA<Conflict>());
        expect(harness.server.writes, isEmpty);
      });
    }

    for (final status in ['queued', 'started']) {
      test('sends nothing while the first scan is $status', () async {
        final (harness, editor) = _editor();
        _scanning(harness, status: status);

        expect(await failureOf(_choose(editor)), isA<NotReady>());
        expect(harness.server.writes, isEmpty);
      });
    }

    test('goes ahead once the first scan ended', () async {
      final (harness, editor) = _editor();
      _scanning(harness, status: 'completed');

      await ok(_choose(editor));

      expect(harness.server.writes, hasLength(1));
    });

    test('does not read commands for an author scanned before', () async {
      final (harness, editor) = _editor();

      await ok(_choose(editor));

      expect(harness.asked, isNot(contains(line(HttpMethod.get, 'command'))));
    });

    test('sends nothing when the commands cannot be read', () async {
      final (harness, editor) = _editor();
      _scanning(harness);
      harness.server.overrides['command'] = FakeReadarr.body('', status: 500);

      expect(await failureOf(_choose(editor)), isA<ServerError>());
      expect(harness.server.writes, isEmpty);
    });

    for (final MapEntry(key: name, value: (answer, type))
        in writeFailures.entries) {
      test('reports $name', () async {
        final (harness, editor) = _editor();
        harness.server.writeAnswer = answer;

        expect((await failureOf(_choose(editor))).runtimeType, type);
      });
    }

    test('refuses what is not a book of this server', () async {
      final (_, editor) = _editor();

      await expectProgrammingError(
        () => editor.setEdition(
          authorRef(1),
          editionId: 1,
          currentId: null,
          switched: true,
          switchesEditions: true,
        ),
      );
    });
  });

  group('what the server does with files', () {
    for (final (name, change, effect)
        in <(String, Map<String, Object?>, EditionEffect)>[
          ('Readarr', {'version': '0.4.18.2805'}, EditionEffect.keepsFiles),
          (
            'Bookshelf',
            {'version': '0.4.21.182', 'packageAuthor': 'pennydreadful'},
            EditionEffect.movesFiles,
          ),
          ('a later version', {'version': '0.4.21.182'}, EditionEffect.unknown),
          ('no version', {'version': 'x'}, EditionEffect.unknown),
        ]) {
      test('is read from the status of $name', () async {
        final (harness, editor) = _editor();
        harness.server.overrides['system/status'] = FakeReadarr.body(
          jsonEncode({...record('system_status'), ...change}),
        );

        expect(await editor.editionEffect(), effect);
      });
    }

    test('is unknown when the status cannot be read', () async {
      final (harness, editor) = _editor();
      harness.server.overrides['system/status'] = FakeReadarr.body(
        '',
        status: 500,
      );

      expect(await editor.editionEffect(), EditionEffect.unknown);
    });
  });

  group('file quality', () {
    test('offers the qualities the server defines', () async {
      final (_, editor) = _editor();

      final choices = await ok(editor.qualities());

      expect(choices.map((choice) => choice.quality.id), [
        for (final definition in records('qualitydefinition'))
          (definition['quality']! as Map<String, Object?>)['id'],
      ]);
    });

    test('is sent for one file with its revision kept', () async {
      final (harness, editor) = _editor();
      final file = await _file(harness, 3);
      final choice = (await ok(editor.qualities()))
          .singleWhere((choice) => choice.quality.id == 10);

      await ok(editor.setQuality(bookRef(15), file, choice));

      final write = harness.server.writes.single;
      expect(write.method, HttpMethod.put);
      expect(write.path, 'api/v1/bookfile/editor');
      expect(sentBody(write), {
        'bookFileIds': [3],
        'quality': {
          'quality': choice.definition,
          'revision': {'version': 1, 'real': 0, 'isRepack': false},
        },
      });
    });

    for (final (name, change) in <(String, void Function(Harness))>[
      ('is gone', (h) => h.server.bookFiles.removeWhere((f) => f['id'] == 3)),
      (
        'has another path',
        (h) =>
            h.server.bookFiles[h.server.bookFiles.indexWhere(
              (f) => f['id'] == 3,
            )] = {
              ...byId(h.server.bookFiles, 3),
              'path': '/elsewhere.mp3',
            },
      ),
      (
        'has another quality',
        (h) =>
            h.server.bookFiles[h.server.bookFiles.indexWhere(
              (f) => f['id'] == 3,
            )] = {
              ...byId(h.server.bookFiles, 3),
              'quality': {
                'quality': {'id': 11, 'name': 'FLAC'},
              },
            },
      ),
    ]) {
      test('is not sent when the file $name', () async {
        final (harness, editor) = _editor();
        final file = await _file(harness, 3);
        final choice = (await ok(editor.qualities())).first;
        change(harness);

        expect(
          await failureOf(editor.setQuality(bookRef(15), file, choice)),
          isA<Conflict>(),
        );
        expect(harness.server.writes, isEmpty);
      });
    }

    for (final (name, status, body, type) in [
      (
        'a refusal of the quality',
        400,
        jsonEncode(record('bookfile_editor_refused')),
        Validation,
      ),
      (
        'a file the server no longer has',
        500,
        '{"message":"Expected query to return 1 rows but returned 0"}',
        NotFound,
      ),
    ]) {
      test('reports $name', () async {
        final (harness, editor) = _editor();
        final file = await _file(harness, 3);
        final choice = (await ok(editor.qualities())).first;
        harness.server.writeAnswer = FakeReadarr.body(
          body,
          status: status,
          write: true,
        );

        final failure = await failureOf(
          editor.setQuality(bookRef(15), file, choice),
        );

        expect(failure.runtimeType, type);
      });
    }
  });

  group('an edition in a manual import', () {
    ImportEditions queue(Harness harness) => harness.queue as ImportEditions;

    test('is one of those of the book', () async {
      final harness = Harness()..server.holdAudioBooks();

      final editions = await ok(queue(harness).importEditions(15));

      expect(editions.map((edition) => edition.id), [23, 24, 25]);
      expect(harness.asked, [line(HttpMethod.get, 'edition')]);
    });

    test('is sent with the check and with the import', () async {
      final recorded = records('manualimport_edition_reprocess');
      final harness = Harness()..server.reprocessed = [recorded.first];
      final chosen = recorded.first['foreignEditionId']! as String;
      final candidate = ManualImportCandidate(
        path: recorded.first['path']! as String,
        size: 1,
        rawJson: const {},
        downloadId: 'download',
        matchedRef: authorRef(2),
        bookId: 15,
      );
      expect(queue(harness).importEditionId(candidate), isNull);

      final moved = queue(harness).onEdition(candidate, chosen);
      expect(queue(harness).importEditionId(moved), chosen);
      expect(harness.server.requests, isEmpty);

      final checked = (await ok(harness.queue.reprocess([moved]))).single;
      final sent =
          (sentBody(harness.server.writes.single)! as List<Object?>).single!
              as Map<String, Object?>;
      expect(sent['foreignEditionId'], chosen);
      expect(sent['bookId'], 15);
      expect(queue(harness).importEditionId(checked), chosen);

      harness.server.requests.clear();
      await ok(harness.queue.importFiles([checked]));
      final body =
          sentBody(harness.server.writes.single)! as Map<String, Object?>;
      final file =
          (body['files']! as List<Object?>).single! as Map<String, Object?>;
      expect(file['foreignEditionId'], chosen);
      expect(file.containsKey('disableReleaseSwitching'), isFalse);
    });
  });
}

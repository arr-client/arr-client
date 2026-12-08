import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

AddChoices _choices({
  int rootFolderId = 1,
  String monitor = 'all',
  bool searchNow = false,
  Set<int> tags = const {1},
  String? newItems,
}) => AddChoices(
  rootFolderId: rootFolderId,
  qualityProfileId: 2,
  metadataProfileId: 2,
  monitorOptionId: monitor,
  searchNow: searchNow,
  tagIds: tags,
  monitorNewItemsId: newItems,
);

AddCandidate _candidate(MediaKind kind, Map<String, Object?> source) =>
    AddCandidate(
      kind: kind,
      title: 'New',
      externalIds: ExternalIds(
        foreignId:
            source[kind == MediaKind.author
                    ? 'foreignAuthorId'
                    : 'foreignBookId']
                as String?,
      ),
      sourceByInstance: {instanceId: source},
    );

Map<String, Object?> _newAuthor() => found(records('search'), 'author').last;

Map<String, Object?> _newBook() => found(records('search'), 'book').last;

Map<String, Object?> _posted(Harness harness) =>
    sentBody(harness.server.writes.single)! as Map<String, Object?>;

void main() {
  group('an author', () {
    test('is posted as found, with the choices', () async {
      final harness = Harness();
      final source = _newAuthor();

      final added = await ok(
        harness.lookup.add(
          _candidate(MediaKind.author, source),
          _choices(monitor: 'future', searchNow: true),
        ),
      );

      expect(added, authorRef(FakeReadarr.addedId));
      final write = harness.server.writes.single;
      expect(write.method, HttpMethod.post);
      expect(write.path, 'api/v1/author');
      expect(write.query, isEmpty);
      final body = _posted(harness);
      expect(body['foreignAuthorId'], source['foreignAuthorId']);
      expect(body['authorName'], source['authorName']);
      expect(body['images'], source['images']);
      expect(body['rootFolderPath'], records('rootfolder').single['path']);
      expect(body['qualityProfileId'], 2);
      expect(body['metadataProfileId'], 2);
      expect(body['tags'], [1]);
      expect(body['monitored'], isTrue);
      expect(body['addOptions'], {
        'monitor': 'future',
        'searchForMissingBooks': true,
      });
    });

    for (final choice in ['all', 'none', 'new']) {
      test('carries what to do with new books: $choice', () async {
        final harness = Harness();

        await ok(
          harness.lookup.add(
            _candidate(MediaKind.author, _newAuthor()),
            _choices(newItems: choice),
          ),
        );

        expect(_posted(harness)['monitorNewItems'], choice);
      });
    }

    test('keeps the found value when no choice is made', () async {
      final harness = Harness();
      final source = _newAuthor();

      await ok(
        harness.lookup.add(_candidate(MediaKind.author, source), _choices()),
      );

      expect(_posted(harness)['monitorNewItems'], source['monitorNewItems']);
    });

    test('does not change the candidate', () async {
      final source = _newAuthor();
      final before = jsonEncode(source);

      await ok(
        Harness().lookup.add(_candidate(MediaKind.author, source), _choices()),
      );

      expect(jsonEncode(source), before);
    });

    test('from another instance is first looked up here', () async {
      final harness = Harness();
      final id = _newAuthor()['foreignAuthorId']! as String;

      await ok(
        harness.lookup.add(
          AddCandidate(
            kind: MediaKind.author,
            title: 'New',
            externalIds: ExternalIds(foreignId: id),
            sourceByInstance: const {
              'i2': {'foreignAuthorId': 'theirs', 'id': 9},
            },
          ),
          _choices(),
        ),
      );

      expect(harness.asked, contains(line(HttpMethod.get, 'search')));
      expect(_posted(harness)['foreignAuthorId'], id);
    });

    test('that the server has is a conflict, with nothing sent', () async {
      final harness = Harness();

      expect(
        await failureOf(
          harness.lookup.add(
            _candidate(
              MediaKind.author,
              found(records('search_existing'), 'author').single,
            ),
            _choices(),
          ),
        ),
        isA<Conflict>(),
      );
      expect(harness.server.writes, isEmpty);
    });

    test('refused as already added is a conflict', () async {
      final harness = Harness();
      final source = _newAuthor();
      harness.server.authors.add({...source, 'id': 7});

      expect(
        await failureOf(
          harness.lookup.add(_candidate(MediaKind.author, source), _choices()),
        ),
        isA<Conflict>(),
      );
      expect(harness.server.writes, hasLength(1));
    });

    for (final fixture in ['author_add_bad_root', 'author_add_bad_profile']) {
      test('keeps the server\'s refusal, as $fixture', () async {
        final harness = Harness()
          ..server.writeAnswer = FakeReadarr.body(
            jsonEncode(records(fixture)),
            status: 400,
            write: true,
          );

        expect(
          await failureOf(
            harness.lookup.add(
              _candidate(MediaKind.author, _newAuthor()),
              _choices(),
            ),
          ),
          isA<Validation>().having((failure) => failure.messages, 'messages', [
            for (final refusal in records(fixture)) refusal['errorMessage'],
          ]),
        );
      });
    }

    test('without its root folder is refused, with nothing sent', () async {
      final harness = Harness();

      expect(
        await failureOf(
          harness.lookup.add(
            _candidate(MediaKind.author, _newAuthor()),
            _choices(rootFolderId: 99),
          ),
        ),
        isA<Validation>(),
      );
      expect(harness.server.writes, isEmpty);
    });
  });

  group('a book', () {
    test('of a new author makes the author with the choices', () async {
      final harness = Harness();
      final source = _newBook();
      final author = source['author']! as Map<String, Object?>;

      final added = await ok(
        harness.lookup.add(
          _candidate(MediaKind.book, source),
          _choices(monitor: 'specificBook', searchNow: true, newItems: 'new'),
        ),
      );

      expect(added, bookRef(FakeReadarr.addedId));
      final write = harness.server.writes.single;
      expect(write.method, HttpMethod.post);
      expect(write.path, 'api/v1/book');
      final body = _posted(harness);
      expect(body['foreignBookId'], source['foreignBookId']);
      expect(body['foreignEditionId'], source['foreignEditionId']);
      expect(body['editions'], source['editions']);
      expect(body['monitored'], isTrue);
      expect(body['addOptions'], {'searchForNewBook': true});
      final sent = body['author']! as Map<String, Object?>;
      expect(sent['foreignAuthorId'], author['foreignAuthorId']);
      expect(sent['rootFolderPath'], records('rootfolder').single['path']);
      expect(sent['qualityProfileId'], 2);
      expect(sent['metadataProfileId'], 2);
      expect(sent['tags'], [1]);
      expect(sent['monitored'], isTrue);
      expect(sent['monitorNewItems'], 'new');
      expect(sent['addOptions'], {
        'monitor': 'future',
        'searchForMissingBooks': false,
        'booksToMonitor': [source['foreignBookId']],
      });
    });

    for (final monitor in [
      'future',
      'missing',
      'existing',
      'first',
      'latest',
      'none',
    ]) {
      test('of a new author given $monitor monitors only the book', () async {
        final harness = Harness();
        final source = _newBook();

        await ok(
          harness.lookup.add(
            _candidate(MediaKind.book, source),
            _choices(monitor: monitor),
          ),
        );

        final body = _posted(harness);
        expect(body['monitored'], isTrue);
        final sent = body['author']! as Map<String, Object?>;
        expect(sent['monitored'], isTrue);
        expect(sent['addOptions'], {
          'monitor': 'future',
          'searchForMissingBooks': false,
          'booksToMonitor': [source['foreignBookId']],
        });
      });
    }

    test('of a new author can ask for every book', () async {
      final harness = Harness();

      await ok(
        harness.lookup.add(
          _candidate(MediaKind.book, _newBook()),
          _choices(searchNow: true),
        ),
      );

      final body = _posted(harness);
      expect(body['addOptions'], {'searchForNewBook': true});
      expect((body['author']! as Map<String, Object?>)['addOptions'], {
        'monitor': 'all',
        'searchForMissingBooks': false,
      });
    });

    test('of a new author without its own id is not sent', () async {
      final harness = Harness();
      final source = {..._newBook()}..remove('foreignBookId');

      expect(
        await failureOf(
          harness.lookup.add(
            _candidate(MediaKind.book, source),
            _choices(monitor: 'specificBook'),
          ),
        ),
        isA<MalformedResponse>(),
      );
      expect(harness.server.writes, isEmpty);
    });

    test('offers only this book first, or every book', () async {
      final options = await ok(Harness().lookup.addOptions(MediaKind.book));

      expect(
        [for (final option in options.monitorOptions) option.id],
        ['specificBook', 'all'],
      );
      expect(
        [for (final option in options.monitorNewItemsOptions) option.id],
        ['all', 'none', 'new'],
      );
    });

    test('leaves the choices of an author add as they were', () async {
      final options = await ok(Harness().lookup.addOptions(MediaKind.author));

      expect(
        [for (final option in options.monitorOptions) option.id],
        ['all', 'future', 'missing', 'existing', 'first', 'latest', 'none'],
      );
      expect(
        [for (final option in options.monitorNewItemsOptions) option.id],
        ['all', 'none', 'new'],
      );
    });

    test('of an author the server has leaves the author as it is', () async {
      final harness = Harness();
      final source = _newBook();
      final author = {
        ...source['author']! as Map<String, Object?>,
        'id': 2,
        'qualityProfileId': 1,
        'metadataProfileId': 1,
        'path': '/redacted/held',
      };
      source['author'] = author;

      await ok(
        harness.lookup.add(
          _candidate(MediaKind.book, source),
          _choices(monitor: 'specificBook', newItems: 'none'),
        ),
      );

      expect(_posted(harness)['author'], author);
    });

    test('that the server has is a conflict, with nothing sent', () async {
      final harness = Harness();

      expect(
        await failureOf(
          harness.lookup.add(
            _candidate(
              MediaKind.book,
              found(records('search_existing'), 'book').single,
            ),
            _choices(),
          ),
        ),
        isA<Conflict>(),
      );
      expect(harness.server.writes, isEmpty);
    });

    test('refused as already added is a conflict', () async {
      final harness = Harness();

      expect(
        await failureOf(
          harness.lookup.add(
            _candidate(MediaKind.book, found(records('search'), 'book').first),
            _choices(),
          ),
        ),
        isA<Conflict>(),
      );
      expect(harness.server.writes, hasLength(1));
    });
  });

  group('a book while its author is first scanned', () {
    Harness scanning(
      Map<String, Object?> source, {
      List<Map<String, Object?>> commands = const [],
      bool waiting = true,
    }) {
      final author = source['author']! as Map<String, Object?>;
      return Harness()
        ..server.authors.add({
          ...author,
          'id': 7,
          if (waiting) 'addOptions': <String, Object?>{'monitor': 'future'},
        })
        ..server.commands = commands;
    }

    Map<String, Object?> running(
      String name, {
      Map<String, Object?> body = const {},
      String status = 'started',
    }) => {'name': name, 'status': status, 'body': body};

    for (final command in [
      running('RefreshAuthor', body: {'authorId': 7}),
      running('RefreshAuthor', status: 'queued'),
      running(
        'BulkRefreshAuthor',
        body: {
          'authorIds': [7],
        },
      ),
      running(
        'RescanFolders',
        body: {
          'authorIds': [7],
        },
      ),
    ]) {
      test('is not added while ${command['name']} is ${command['status']}, '
          'body ${command['body']}', () async {
        final source = _newBook();
        final harness = scanning(source, commands: [command]);

        expect(
          await failureOf(
            harness.lookup.add(_candidate(MediaKind.book, source), _choices()),
          ),
          isA<NotReady>(),
        );
        expect(harness.server.writes, isEmpty);
      });
    }

    for (final (name, command, waiting) in [
      (
        'a refresh of another author',
        running('RefreshAuthor', body: {'authorId': 8}),
        true,
      ),
      (
        'a finished scan',
        running('RefreshAuthor', body: {'authorId': 7}, status: 'completed'),
        true,
      ),
      ('a search', running('BookSearch'), true),
      (
        'a refresh of an author scanned long ago',
        running('RefreshAuthor', body: {'authorId': 7}),
        false,
      ),
    ]) {
      test('is added to the author held during $name', () async {
        final source = _newBook();
        final harness = scanning(source, commands: [command], waiting: waiting);

        await ok(
          harness.lookup.add(
            _candidate(MediaKind.book, source),
            _choices(monitor: 'specificBook', searchNow: true),
          ),
        );

        final body = _posted(harness);
        expect((body['author']! as Map<String, Object?>)['id'], 7);
        expect(body['addOptions'], {'searchForNewBook': true});
      });
    }

    test('is not added when the commands cannot be read', () async {
      final source = _newBook();
      final harness = scanning(source);
      harness.server.overrides['command'] = FakeReadarr.body('', status: 500);

      expect(
        await failureOf(
          harness.lookup.add(_candidate(MediaKind.book, source), _choices()),
        ),
        isA<ServerError>(),
      );
      expect(harness.server.writes, isEmpty);
    });
  });

  group('failures', () {
    for (final MapEntry(key: cause, value: (answer, expected))
        in writeFailures.entries) {
      test('$cause is reported and the add is sent once', () async {
        final harness = Harness()..server.writeAnswer = answer;

        final failure = await failureOf(
          harness.lookup.add(
            _candidate(MediaKind.author, _newAuthor()),
            _choices(),
          ),
        );

        expect(failure.runtimeType, expected);
        expect(harness.server.writes, hasLength(1));
      });
    }

    test('an accepted add that names nothing has an unknown outcome', () async {
      final harness = Harness()
        ..server.writeAnswer = FakeReadarr.body('{', status: 201);

      expect(
        await failureOf(
          harness.lookup.add(
            _candidate(MediaKind.author, _newAuthor()),
            _choices(),
          ),
        ),
        isA<OutcomeUnknown>(),
      );
    });

    test('nothing else can be added', () async {
      final harness = Harness();

      await expectProgrammingError(
        () => harness.lookup.add(
          _candidate(MediaKind.movie, _newAuthor()),
          _choices(),
        ),
      );

      expect(harness.server.requests, isEmpty);
    });
  });
}

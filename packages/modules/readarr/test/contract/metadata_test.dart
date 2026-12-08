import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

String _json(String name, [String version = recordedVersion]) =>
    jsonEncode(record(name, version));

AddCandidate _toAdd(Map<String, Object?> author) => AddCandidate(
  kind: MediaKind.author,
  title: 'Author',
  externalIds: ExternalIds(foreignId: author['foreignAuthorId']! as String),
  sourceByInstance: {instanceId: author},
);

const _choices = AddChoices(
  rootFolderId: 1,
  qualityProfileId: 1,
  metadataProfileId: 1,
  monitorOptionId: 'all',
  searchNow: false,
);

Future<ServiceFailure> _addAnswered(
  Result<ServiceResponse, HttpError> answer,
) async {
  final harness = Harness();
  harness.server.writeAnswer = answer;
  final author = {
    ...found(records('search'), 'author').first,
    'foreignAuthorId': 'new',
  };
  return failureOf(harness.lookup.add(_toAdd(author), _choices));
}

Future<ServiceFailure> _searchAnswered(
  Result<ServiceResponse, HttpError> answer,
) async {
  final harness = Harness();
  harness.server.overrides['search'] = answer;
  return failureOf(harness.lookup.lookup('dracula'));
}

Future<AddCandidate> _first(
  MediaKind kind,
  List<Map<String, Object?>> results,
) async {
  final harness = Harness()..server.search = results;
  final candidates = await ok(harness.lookup.lookup(FakeReadarr.searchTerm));
  return candidates.firstWhere((candidate) => candidate.kind == kind);
}

void main() {
  group('facts of a result', () {
    test('a book of a series, as Bookshelf answered it', () async {
      final results = records('search_work', bookshelfVersion);
      final raw = found(results, 'book').single;

      final facts = (await _first(MediaKind.book, results)).facts;

      expect(facts.series, raw['seriesTitle']);
      expect(facts.rating, 4.5);
      expect(facts.ratingScale, 5);
      expect(facts.genres, raw['genres']);
      expect(facts.pageCount, 576);
      expect(facts.disambiguation, isNull);
      expect(facts.status, SeriesStatus.unknown);
    });

    test('an author has a status and no rating of nought', () async {
      final facts = (await _first(
        MediaKind.author,
        records('search_work', bookshelfVersion),
      )).facts;

      expect(facts.status, SeriesStatus.continuing);
      expect(facts.showsContinuing, isTrue);
      expect(facts.rating, isNull);
      expect(facts.series, isNull);
      expect(facts.pageCount, isNull);
    });

    test('an author who is told apart and has ended', () async {
      final facts = (await _first(MediaKind.author, [
        {
          'author': {
            ...found(records('search'), 'author').first,
            'status': 'ended',
            'disambiguation': 'the younger',
            'ratings': {'votes': 4, 'value': 3.5},
          },
        },
      ])).facts;

      expect(facts.status, SeriesStatus.ended);
      expect(facts.disambiguation, 'the younger');
      expect(facts.rating, 3.5);
    });

    test('an author shows no genres, which are of books', () async {
      final facts = (await _first(MediaKind.author, [
        {
          'author': {
            ...found(records('search'), 'author').first,
            'genres': ['Horror'],
          },
        },
      ])).facts;

      expect(facts.genres, isEmpty);
    });

    test('what the server leaves empty is left out', () async {
      final facts = (await _first(MediaKind.book, records('search'))).facts;

      expect(facts.series, isNull);
      expect(facts.disambiguation, isNull);
      expect(facts.genres, isEmpty);
    });
  });

  group('an error the server reports names the metadata source', () {
    test('for a search by id with metadata down', () async {
      final failure = await _searchAnswered(
        FakeReadarr.body(_json('search_id_metadata_down'), status: 503),
      );

      expect(failure, isA<ServerError>());
      expect(failure.hint, isNotNull);
    });

    test('for a search by name on Bookshelf', () async {
      final failure = await _searchAnswered(
        FakeReadarr.body(
          _json('search_metadata_down', bookshelfVersion),
          status: 503,
        ),
      );

      expect(failure.hint, isNotNull);
    });

    test('for an add with metadata down', () async {
      final failure = await _addAnswered(
        FakeReadarr.body(
          _json('author_add_metadata_down'),
          status: 500,
          write: true,
        ),
      );

      expect(failure, isA<ServerError>());
      expect(failure.hint, isNotNull);
    });

    test('for an add of what the metadata source does not know', () async {
      final failure = await _addAnswered(
        FakeReadarr.body(
          jsonEncode(
            records('author_add_unknown_to_metadata', bookshelfVersion),
          ),
          status: 400,
          write: true,
        ),
      );

      expect(failure, isA<Validation>());
      expect(failure.hint, isNotNull);
    });

    test('not for a refusal of the choices', () async {
      final failure = await _addAnswered(
        FakeReadarr.body(
          jsonEncode(records('author_add_bad_root')),
          status: 400,
          write: true,
        ),
      );

      expect(failure, isA<Validation>());
      expect(failure.hint, isNull);
    });

    test('not for the error page of something in between', () async {
      final failure = await _searchAnswered(
        FakeReadarr.body(
          '<html>Service Unavailable</html>',
          status: 503,
          contentType: 'text/html',
        ),
      );

      expect(failure, isA<ServerError>());
      expect(failure.hint, isNull);
    });

    test('not for a server that cannot be reached', () async {
      final failure = await _searchAnswered(
        const Err(HttpError(Unreachable())),
      );

      expect(failure.hint, isNull);
    });
  });

  group('an empty answer to a search by id', () {
    final candidate = const AddCandidate(
      kind: MediaKind.book,
      title: 'Elsewhere',
      externalIds: ExternalIds(foreignId: '1'),
    );

    test('can be the metadata source', () async {
      final harness = Harness();
      harness.server.overrides['search'] = FakeReadarr.body('[]');

      final failure = await failureOf(harness.lookup.find(candidate));

      expect(failure, isA<NotFound>());
      expect(failure.hint, isNotNull);
    });

    test('is not claimed when the server answered with other books', () async {
      final harness = Harness();
      harness.server.overrides['search'] = FakeReadarr.body(
        jsonEncode(records('search')),
      );

      final failure = await failureOf(harness.lookup.find(candidate));

      expect(failure, isA<NotFound>());
      expect(failure.hint, isNull);
    });
  });

  test('explains an empty answer and links to the wiki', () {
    final lookup = Harness().lookup as ExplainedLookup;

    expect(lookup.helpPage.host, 'github.com');
    expect(lookup.helpPage.path, endsWith('/wiki/Music-and-books'));
    final anchors = [
      for (final line in File(
        '../../../docs/wiki/Music-and-books.md',
      ).readAsLinesSync())
        if (line.startsWith('#'))
          line
              .replaceFirst(RegExp('^#+ '), '')
              .toLowerCase()
              .replaceAll(RegExp('[^a-z0-9 -]'), '')
              .replaceAll(' ', '-'),
    ];
    expect(anchors, contains(lookup.helpPage.fragment));
  });
}

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prowlarr/src/models/indexer_cache.dart';
import 'package:prowlarr/src/screens/indexers_view.dart';

final _now = DateTime.utc(2026, 12, 9, 12);

Indexer _indexer(
  int id,
  String name, {
  bool enabled = true,
  DateTime? until,
  int? priority,
}) => Indexer(
  id: id,
  name: name,
  protocol: DownloadProtocol.torrent,
  enabled: enabled,
  failureUntil: until,
  priority: priority,
);

List<String> _names(
  List<Indexer> all, {
  IndexerSort sort = IndexerSort.name,
  IndexerState? state,
  String name = '',
}) => [
  for (final indexer in arrangeIndexers(
    all,
    sort: sort,
    state: state,
    name: name,
    now: _now,
  ))
    indexer.name,
];

void main() {
  final all = [
    _indexer(1, 'delta', priority: 10),
    _indexer(2, 'Alpha', priority: 30, enabled: false),
    _indexer(3, 'charlie', until: _now.add(const Duration(hours: 1))),
    _indexer(
      4,
      'Bravo',
      priority: 10,
      until: _now.subtract(const Duration(hours: 1)),
    ),
  ];

  group('the state of an indexer', () {
    test('is off before everything else', () {
      expect(
        indexerStateOf(
          _indexer(
            1,
            'a',
            enabled: false,
            until: _now.add(const Duration(days: 1)),
          ),
          _now,
        ),
        IndexerState.off,
      );
    });

    test('is paused only until the time passes', () {
      expect(
        indexerStateOf(
          _indexer(1, 'a', until: _now.add(const Duration(seconds: 1))),
          _now,
        ),
        IndexerState.paused,
      );
      expect(
        indexerStateOf(_indexer(1, 'a', until: _now), _now),
        IndexerState.working,
      );
      expect(indexerStateOf(_indexer(1, 'a'), _now), IndexerState.working);
    });
  });

  group('the arrangement', () {
    test('sorts by name without regard to case, then by number', () {
      expect(_names(all), ['Alpha', 'Bravo', 'charlie', 'delta']);
      expect(_names([_indexer(9, 'same'), _indexer(3, 'Same')]), [
        'Same',
        'same',
      ]);
    });

    test('sorts by priority, 1 first, those without last, ties by name', () {
      expect(_names(all, sort: IndexerSort.priority), [
        'Bravo',
        'delta',
        'Alpha',
        'charlie',
      ]);
    });

    test('sorts by state: working, paused, off, ties by name', () {
      expect(_names(all, sort: IndexerSort.state), [
        'Bravo',
        'delta',
        'charlie',
        'Alpha',
      ]);
    });

    test('keeps one state', () {
      expect(_names(all, state: IndexerState.paused), ['charlie']);
      expect(_names(all, state: IndexerState.off), ['Alpha']);
      expect(_names(all, state: IndexerState.working), ['Bravo', 'delta']);
    });

    test(
      'finds by part of a name, without regard to case or spaces round it',
      () {
        expect(_names(all, name: ' ALP '), ['Alpha']);
        expect(_names(all, name: 'l'), ['Alpha', 'charlie', 'delta']);
        expect(_names(all, name: 'zzz'), isEmpty);
      },
    );

    test('finds a composed and a decomposed letter alike', () {
      final unicode = [
        _indexer(1, 'Caf\u00e9 Noir'),
        _indexer(2, 'Cafe\u0301 Blanc'),
        _indexer(3, 'Cafe Rouge'),
        _indexer(4, 'Stra\u00dfe'),
        _indexer(5, 'MA\u00d1ANA'),
      ];

      expect(
        _names(unicode, name: 'caf\u00e9'),
        unorderedEquals(['Caf\u00e9 Noir', 'Cafe\u0301 Blanc', 'Cafe Rouge']),
      );
      expect(_names(unicode, name: 'cafe\u0301 n'), ['Caf\u00e9 Noir']);
      expect(_names(unicode, name: 'CAFE'), hasLength(3));
      expect(_names(unicode, name: 'man\u0303ana'), ['MA\u00d1ANA']);
      expect(_names(unicode, name: 'mañana'), ['MA\u00d1ANA']);
    });

    test('matches the cleaned text the row shows', () {
      expect(_names([_indexer(1, 'Al\tpha\n')], name: 'al pha'), ['Al\tpha\n']);
    });

    test('combines the state and the name', () {
      expect(_names(all, state: IndexerState.working, name: 'l'), ['delta']);
    });

    test('does not change the list it is given', () {
      final before = [...all];
      _names(all, sort: IndexerSort.priority);
      expect(all, before);
    });
  });

  group('the kept copy of the indexers', () {
    test('comes back as it was', () {
      final indexers = [
        Indexer(
          id: 7,
          name: 'Seven',
          protocol: DownloadProtocol.usenet,
          enabled: false,
          failureUntil: DateTime.utc(2999),
          lastFailure: DateTime.utc(2026, 11, 26, 21, 34, 29),
          failuresRead: false,
          supportsPagination: true,
          privacy: IndexerPrivacy.semiPrivate,
          priority: 12,
          content: {IndexerContent.audio, IndexerContent.books},
        ),
        _indexer(8, 'Eight'),
      ];

      final back = decodeIndexers(encodeIndexers(indexers))!;

      expect(back, hasLength(2));
      final first = back.first;
      expect(first.id, 7);
      expect(first.name, 'Seven');
      expect(first.protocol, DownloadProtocol.usenet);
      expect(first.enabled, isFalse);
      expect(first.failureUntil, DateTime.utc(2999));
      expect(first.lastFailure, DateTime.utc(2026, 11, 26, 21, 34, 29));
      expect(first.failuresRead, isFalse);
      expect(first.supportsPagination, isTrue);
      expect(first.privacy, IndexerPrivacy.semiPrivate);
      expect(first.priority, 12);
      expect(first.content, {IndexerContent.audio, IndexerContent.books});
      expect(back.last.priority, isNull);
      expect(back.last.failureUntil, isNull);
    });

    test('is nothing when it cannot be understood', () {
      for (final body in [
        '[',
        '{}',
        '[1]',
        '[{}]',
        '[{"id":"x","name":"a","content":[]}]',
        '[{"id":1,"name":2,"content":[]}]',
        '[{"id":1,"name":"a"}]',
      ]) {
        expect(decodeIndexers(body), isNull, reason: body);
      }
    });

    test('leaves out what it does not know', () {
      final back = decodeIndexers(
        '[{"id":1,"name":"a","protocol":"new","privacy":"new",'
        '"content":["movies","tomorrow"]}]',
      )!;

      expect(back.single.protocol, DownloadProtocol.unknown);
      expect(back.single.privacy, IndexerPrivacy.unknown);
      expect(back.single.content, {IndexerContent.movies});
    });
  });
}

library;

import 'package:arr_client/features/library/library_entry.dart';
import 'package:arr_client/features/library/library_query.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ordering_support.dart';

Movie _item(String title, {int? profile, bool monitored = true}) => Movie(
  ref: ItemRef(
    instanceId: 'a',
    kind: MediaKind.movie,
    remoteId: title.hashCode,
  ),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: monitored,
  state: ItemState.downloaded,
  qualityProfileId: profile,
);

List<String> _titles(List<LibraryEntry> entries) => [
  for (final entry in entries) entry.item.title,
];

final _low = <String, LibraryFact>{
  'monitoredStatus': StatusFact(monitored: false, continuing: false),
  'network': TextFact('abc'),
  'qualityProfile': TextFact('abc'),
  'nextAiring': _earlier,
  'previousAiring': _earlier,
  'seasons': CountFact(2),
  'episodeProgress': ProgressFact(files: 1, episodes: 10),
  'episodeCount': CountFact(2),
  'latestSeason': CountFact(2),
  'path': TextFact('abc'),
  'rating': RatingFact(5),
  'tags': TextFact('abc'),
};

final _high = <String, LibraryFact>{
  'monitoredStatus': StatusFact(monitored: true, continuing: true),
  'network': TextFact('xyz'),
  'qualityProfile': TextFact('xyz'),
  'nextAiring': _later,
  'previousAiring': _later,
  'seasons': CountFact(9),
  'episodeProgress': ProgressFact(files: 9, episodes: 10),
  'episodeCount': CountFact(90),
  'latestSeason': CountFact(9),
  'path': TextFact('xyz'),
  'rating': RatingFact(8),
  'tags': TextFact('xyz'),
};

final _earlier = DateFact(_early);
final _later = DateFact(_late);
final _early = DateTime.utc(2026, 12, 8);
final _late = DateTime.utc(2026, 12, 20);

void main() {
  group('sorting by a key only some services offer', () {
    for (final field in _low.keys) {
      group(field, () {
        final ordering = ScriptedOrdering(
          facts: {
            field: {
              'Alpha': _low[field]!,
              'Bravo': _high[field]!,
              'Charlie': _low[field]!,
            },
          },
        );
        final entries = [
          for (final title in ['Delta', 'Bravo', 'Charlie', 'Alpha'])
            LibraryEntry(_item(title), ordering: ordering),
        ];
        List<String> by({required bool ascending}) => _titles(
          sortEntries(entries, LibrarySort(field: field, ascending: ascending)),
        );

        test('ascending puts the smallest first, ties by title', () {
          expect(by(ascending: true), ['Alpha', 'Charlie', 'Bravo', 'Delta']);
        });

        test('descending puts the largest first, ties still by title', () {
          expect(by(ascending: false), ['Bravo', 'Alpha', 'Charlie', 'Delta']);
        });

        test('what has no value is last either way and never dropped', () {
          for (final ascending in [true, false]) {
            final order = by(ascending: ascending);
            expect(order, hasLength(4));
            expect(order.last, 'Delta');
          }
        });
      });
    }

    test('without the capability the order is by title', () {
      final plain = [
        for (final title in ['Delta', 'Bravo', 'Charlie', 'Alpha'])
          LibraryEntry(_item(title)),
      ];

      expect(
        _titles(sortEntries(plain, const LibrarySort(field: 'nextAiring'))),
        ['Alpha', 'Bravo', 'Charlie', 'Delta'],
      );
    });

    test('episode progress breaks a tie by the number of episodes', () {
      final ordering = ScriptedOrdering(
        facts: {
          'episodeProgress': {
            'Alpha': const ProgressFact(files: 0, episodes: 10),
            'Bravo': const ProgressFact(files: 0, episodes: 100),
            'Charlie': const ProgressFact(files: 0, episodes: 0),
          },
        },
      );
      final entries = [
        for (final title in ['Alpha', 'Bravo', 'Charlie'])
          LibraryEntry(_item(title), ordering: ordering),
      ];

      expect(
        _titles(
          sortEntries(entries, const LibrarySort(field: 'episodeProgress')),
        ),
        ['Alpha', 'Bravo', 'Charlie'],
      );
    });

    test('the quality profile is sorted by its name on the instance', () {
      final ordering = ScriptedOrdering();
      final entries = [
        LibraryEntry(_item('Alpha', profile: 1), ordering: ordering),
        LibraryEntry(_item('Bravo', profile: 2), ordering: ordering),
        LibraryEntry(_item('Charlie', profile: 3), ordering: ordering),
        LibraryEntry(_item('Delta'), ordering: ordering),
      ];
      const names = LibraryNames(profiles: {1: 'Zed', 2: 'Any', 3: 'HD'});

      final sorted = sortEntries(
        entries,
        const LibrarySort(field: 'qualityProfile'),
        names: (_) => names,
      );

      expect(_titles(sorted), ['Bravo', 'Charlie', 'Alpha', 'Delta']);
    });

    test('names are asked of the instance of each entry', () {
      final ordering = ScriptedOrdering();
      final entries = [
        LibraryEntry(_item('Alpha', profile: 1), ordering: ordering),
      ];
      final asked = <String>[];

      sortEntries(
        entries,
        const LibrarySort(field: 'qualityProfile'),
        names: (instanceId) {
          asked.add(instanceId);
          return const LibraryNames();
        },
      );

      expect(asked, ['a']);
    });
  });

  group('the fields offered', () {
    test('four without the capability, in the order they always had', () {
      expect(LibrarySortField.offered(null), [
        LibrarySortField.title,
        LibrarySortField.added,
        LibrarySortField.year,
        LibrarySortField.size,
      ]);
    });

    test('Sonarr\'s fifteen and the year with it', () {
      final offered = LibrarySortField.offered(ScriptedOrdering());

      expect(offered.map((field) => field.name), sonarrFields);
    });

    test('a name this version does not know is skipped', () {
      final ordering = _Narrow();

      expect(LibrarySortField.offered(ordering), [LibrarySortField.title]);
    });

    test('a text key starts ascending, the others descending', () {
      expect(LibrarySortField.title.ascendingFirst, isTrue);
      expect(LibrarySortField.network.ascendingFirst, isTrue);
      expect(LibrarySortField.nextAiring.ascendingFirst, isTrue);
      expect(LibrarySortField.previousAiring.ascendingFirst, isFalse);
      expect(LibrarySortField.episodeProgress.ascendingFirst, isFalse);
    });
  });

  group('quick filters', () {
    final ordering = ScriptedOrdering(
      quick: {
        'continuing': {'Alpha', 'Charlie'},
        'ended': {'Bravo'},
        'missing': {'Charlie'},
      },
    );
    final entries = [
      LibraryEntry(_item('Alpha'), ordering: ordering),
      LibraryEntry(_item('Bravo', monitored: false), ordering: ordering),
      LibraryEntry(_item('Charlie'), ordering: ordering),
    ];

    List<String> by(LibraryFilters filters) =>
        _titles(filterEntries(entries, filters, {'a'}));

    test('each key narrows by the service\'s own rule', () {
      expect(by(const LibraryFilters(quick: 'continuing')), [
        'Alpha',
        'Charlie',
      ]);
      expect(by(const LibraryFilters(quick: 'ended')), ['Bravo']);
      expect(by(const LibraryFilters(quick: 'missing')), ['Charlie']);
    });

    test('no filter passes the list as it is, a quick one does not', () {
      expect(
        identical(
          filterEntries(entries, const LibraryFilters(), {'a'}),
          entries,
        ),
        isTrue,
      );
      expect(by(const LibraryFilters(quick: 'ended')), isNot(hasLength(3)));
    });

    test('it combines with the other filters', () {
      expect(
        by(const LibraryFilters(quick: 'continuing', monitored: false)),
        isEmpty,
      );
      expect(by(const LibraryFilters(quick: 'continuing', text: 'ch')), [
        'Charlie',
      ]);
    });

    test('an entry of a service without the rule is not dropped by it', () {
      final plain = [LibraryEntry(_item('Alpha'))];

      expect(
        filterEntries(plain, const LibraryFilters(quick: 'missing'), {'a'}),
        plain,
      );
    });

    test('the chips choose one at a time, as Sonarr\'s menu does', () {
      var filters = const LibraryFilters(text: 'x');
      expect(quickSelected(filters), quickAll);

      filters = quickApplied(filters, quickMonitored);
      expect(filters.monitored, isTrue);
      expect(quickSelected(filters), quickMonitored);

      filters = quickApplied(filters, 'missing');
      expect(filters.monitored, isNull);
      expect(filters.quick, 'missing');
      expect(quickSelected(filters), 'missing');

      filters = quickApplied(filters, quickUnmonitored);
      expect(filters.monitored, isFalse);
      expect(filters.quick, isNull);
      expect(quickSelected(filters), quickUnmonitored);

      filters = quickApplied(filters, quickAll);
      expect(filters.monitored, isNull);
      expect(quickSelected(filters), quickAll);
      expect(filters.text, 'x');
    });

    test('the chips are the three every service has and the service\'s', () {
      expect(quickChoices(ordering), [
        quickAll,
        quickMonitored,
        quickUnmonitored,
        'continuing',
        'ended',
        'missing',
      ]);
    });
  });
}

class _Narrow extends ScriptedOrdering {
  @override
  List<String> get sortFields => ['title', 'popularity'];
}

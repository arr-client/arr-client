library;

import 'package:arr_client/features/calendar/merge.dart';
import 'package:arr_client/features/calendar/service_answer.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

final _from = DateTime(2026, 11, 26);
final _to = DateTime(2026, 12, 26);

ServiceAnswer<DiscoveryTitle> _seerr(
  List<DiscoveryTitle> titles, {
  String id = 'seerr',
  String name = 'Seerr',
}) => ServiceAnswer(instanceId: id, name: name, loading: false, value: titles);

CalendarEvent _held(
  String title, {
  MediaKind kind = MediaKind.movie,
  String? group,
}) => CalendarEvent(
  itemRef: ItemRef(instanceId: 'films', kind: kind, remoteId: 1),
  title: title,
  groupTitle: group,
  date: DateTime(2026, 12, 1),
  dateKind: CalendarDateKind.digitalRelease,
  state: ItemState.missing,
);

Map<DateTime, List<UnlistedRelease>> _merge(
  List<ServiceAnswer<DiscoveryTitle>>? answers, {
  List<CalendarEvent> library = const [],
  DateTime? from,
  DateTime? to,
}) => unlistedByDay(answers, library, from: from ?? _from, to: to ?? _to);

List<String> _names(Map<DateTime, List<UnlistedRelease>> days) => [
  for (final day in days.values)
    for (final release in day) release.title.title,
];

void main() {
  group('releases not in the library', () {
    test('are grouped by the day of their release date', () {
      final days = _merge([
        _seerr([
          upcoming(1, 'A', DateTime(2026, 12, 2)),
          upcoming(2, 'B', DateTime(2026, 12, 2)),
          upcoming(3, 'C', DateTime(2026, 12, 5)),
        ]),
      ]);

      expect(days.keys, [DateTime(2026, 12, 2), DateTime(2026, 12, 5)]);
      expect(days[DateTime(2026, 12, 2)]!.length, 2);
      expect(days[DateTime(2026, 12, 5)]!.single.title.title, 'C');
    });

    test('carry the service they were read from', () {
      final days = _merge([
        _seerr([upcoming(1, 'A', DateTime(2026, 12, 2))], id: 'seerr-1'),
      ]);

      final release = days.values.single.single;
      expect(release.instanceId, 'seerr-1');
      expect(release.service, 'Seerr');
    });

    test('are ordered by day, then by name, then by the order read', () {
      final days = _merge([
        _seerr([
          upcoming(1, 'Aardvark', DateTime(2026, 12, 9)),
          upcoming(2, 'Bravo', DateTime(2026, 12, 2)),
          upcoming(3, 'alpha', DateTime(2026, 12, 2)),
          upcoming(
            4,
            'Same',
            DateTime(2026, 12, 4),
            type: DiscoveryMediaType.series,
          ),
          upcoming(5, 'Same', DateTime(2026, 12, 4)),
        ]),
      ]);

      expect(_names(days), ['alpha', 'Bravo', 'Same', 'Same', 'Aardvark']);
      expect(
        [
          for (final release in days[DateTime(2026, 12, 4)]!)
            release.title.tmdbId,
        ],
        [4, 5],
      );
      expect(days.keys.toList(), [
        DateTime(2026, 12, 2),
        DateTime(2026, 12, 4),
        DateTime(2026, 12, 9),
      ]);
    });

    test('keep the first day of the range and drop the day it ends on', () {
      final days = _merge([
        _seerr([
          upcoming(1, 'Before', DateTime(2026, 11, 25)),
          upcoming(2, 'First', DateTime(2026, 11, 26)),
          upcoming(3, 'Last', DateTime(2026, 12, 25)),
          upcoming(4, 'After', DateTime(2026, 12, 26)),
        ]),
      ]);

      expect(_names(days), ['First', 'Last']);
    });

    test('follow the range they are asked for', () {
      final answers = [
        _seerr([
          upcoming(1, 'Early', DateTime(2026, 12, 2)),
          upcoming(2, 'Late', DateTime(2027, 1, 2)),
        ]),
      ];

      expect(
        _names(_merge(answers, from: DateTime(2027, 1), to: DateTime(2027, 2))),
        ['Late'],
      );
      expect(
        _names(
          _merge(answers, from: DateTime(2026, 12), to: DateTime(2027, 1)),
        ),
        ['Early'],
      );
    });

    test('skip a title with no release date', () {
      final days = _merge([
        _seerr([
          DiscoveryTitle(
            tmdbId: 1,
            mediaType: DiscoveryMediaType.movie,
            title: 'Undated',
            availability: Availability.unknown,
            availability4k: Availability.unknown,
          ),
        ]),
      ]);

      expect(days, isEmpty);
    });

    test('are none without a Seerr', () {
      expect(_merge(null), isEmpty);
      expect(_merge(const []), isEmpty);
    });

    test('are none from a service that failed, and a stale answer stays', () {
      final failed = ServiceAnswer<DiscoveryTitle>(
        instanceId: 'seerr',
        name: 'Seerr',
        loading: false,
        failure: const Unreachable(),
      );
      final stale = _seerr([upcoming(1, 'Kept', DateTime(2026, 12, 2))])
          .failed(const Unreachable());
      final reading = const ServiceAnswer<DiscoveryTitle>(
        instanceId: 'seerr',
        name: 'Seerr',
        loading: true,
      );

      expect(_merge([failed]), isEmpty);
      expect(_merge([reading]), isEmpty);
      expect(_names(_merge([stale])), ['Kept']);
    });

    test('are not listed twice when two pages repeat a title', () {
      final days = _merge([
        _seerr([
          upcoming(1, 'Repeat', DateTime(2026, 12, 2)),
          upcoming(1, 'Repeat', DateTime(2026, 12, 2)),
        ]),
      ]);

      expect(_names(days), ['Repeat']);
    });

    test('keep a movie and a series that share a number', () {
      final days = _merge([
        _seerr([
          upcoming(1, 'Film', DateTime(2026, 12, 2)),
          upcoming(
            1,
            'Show',
            DateTime(2026, 12, 2),
            type: DiscoveryMediaType.series,
          ),
        ]),
      ]);

      expect(_names(days), ['Film', 'Show']);
    });

    test('keep a title that two Seerr services both offer', () {
      final days = _merge([
        _seerr([upcoming(1, 'Film', DateTime(2026, 12, 2))], id: 'one'),
        _seerr([upcoming(1, 'Film', DateTime(2026, 12, 2))], id: 'two'),
      ]);

      expect(_names(days), ['Film', 'Film']);
    });

    final held = <String, DiscoveryTitle>{
      'available': upcoming(
        1,
        'T',
        DateTime(2026, 12, 2),
        availability: Availability.available,
      ),
      'partly available': upcoming(
        1,
        'T',
        DateTime(2026, 12, 2),
        availability: Availability.partial,
      ),
      'being fetched': upcoming(
        1,
        'T',
        DateTime(2026, 12, 2),
        availability: Availability.processing,
      ),
      'waiting for approval': upcoming(
        1,
        'T',
        DateTime(2026, 12, 2),
        availability: Availability.pending,
      ),
      'blocklisted': upcoming(
        1,
        'T',
        DateTime(2026, 12, 2),
        availability: Availability.blocklisted,
      ),
      'available in 4K': upcoming(
        1,
        'T',
        DateTime(2026, 12, 2),
        availability4k: Availability.available,
      ),
      'requested': upcoming(
        1,
        'T',
        DateTime(2026, 12, 2),
        requestStatus: RequestStatus.pending,
      ),
      'requested in 4K': upcoming(
        1,
        'T',
        DateTime(2026, 12, 2),
        requestStatus4k: RequestStatus.approved,
      ),
      'with an active request': upcoming(
        1,
        'T',
        DateTime(2026, 12, 2),
        hasActiveRequest: true,
      ),
      'with a request on record': upcoming(
        1,
        'T',
        DateTime(2026, 12, 2),
        requests: const [
          ExistingRequest(id: 5, status: RequestStatus.declined, is4k: false),
        ],
      ),
    };
    for (final MapEntry(:key, :value) in held.entries) {
      test('leave out a title that is $key', () {
        expect(
          _merge([
            _seerr([value]),
          ]),
          isEmpty,
        );
      });
    }

    test('leave out a movie the calendar of the library already lists', () {
      final days = _merge(
        [
          _seerr([
            upcoming(1, 'The  Film', DateTime(2026, 12, 2)),
            upcoming(2, 'Other', DateTime(2026, 12, 2)),
          ]),
        ],
        library: [_held('the film')],
      );

      expect(_names(days), ['Other']);
    });

    test('match a library title whatever its spaces around', () {
      final days = _merge(
        [
          _seerr([upcoming(1, 'The Film', DateTime(2026, 12, 2))]),
        ],
        library: [_held('  The Film  ')],
      );

      expect(days, isEmpty);
    });

    test('leave out a series whose episodes the library already lists', () {
      final days = _merge(
        [
          _seerr([
            upcoming(
              1,
              'Big Show',
              DateTime(2026, 12, 2),
              type: DiscoveryMediaType.series,
            ),
            upcoming(
              2,
              'New Show',
              DateTime(2026, 12, 2),
              type: DiscoveryMediaType.series,
            ),
          ]),
        ],
        library: [
          _held(
            'Big Show - S01E01 - Pilot',
            kind: MediaKind.episode,
            group: 'Big Show',
          ),
        ],
      );

      expect(_names(days), ['New Show']);
    });

    test('keep a series that shares its name with a library movie', () {
      final days = _merge(
        [
          _seerr([
            upcoming(
              1,
              'Same Name',
              DateTime(2026, 12, 2),
              type: DiscoveryMediaType.series,
            ),
          ]),
        ],
        library: [_held('Same Name')],
      );

      expect(_names(days), ['Same Name']);
    });

    test('keep a movie that shares its name with a library series', () {
      final days = _merge(
        [
          _seerr([upcoming(1, 'Same Name', DateTime(2026, 12, 2))]),
        ],
        library: [
          _held(
            'Same Name - S01E01',
            kind: MediaKind.episode,
            group: 'Same Name',
          ),
        ],
      );

      expect(_names(days), ['Same Name']);
    });
  });
}

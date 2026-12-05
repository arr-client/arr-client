import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

List<Map<String, Object?>> _recorded(String name) => (jsonDecode(
  File('test/fixtures/4.0.0.748/$name.json').readAsStringSync(),
) as List<Object?>).cast<Map<String, Object?>>();

class _Old extends FakeSonarr {
  _Old({this.known = const {}, this.twice = false});

  final bool twice;

  final Map<String, List<int>> known;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final path = request.path.substring('api/v3/'.length);
    if (path != 'series' && path != 'series/lookup') {
      return super.send(request);
    }
    requests.add(request);
    if (path == 'series') {
      return FakeSonarr.body(jsonEncode(_recorded('series')));
    }
    final lookup = _recorded('series_lookup');
    final term = request.query['term']!.single;
    final tvdbIds = known[term];
    return FakeSonarr.body(
      jsonEncode([
        for (final record in lookup)
          if (tvdbIds != null && tvdbIds.contains(record['tvdbId'])) ...[
            record,
            if (twice) {...record, 'tvdbId': 1},
          ],
      ]),
    );
  }
}

DiscoveryEntry _entry(String title, int? year, {int tmdb = 777, int? tvdb}) =>
    DiscoveryEntry(
      tmdbId: tmdb,
      mediaType: DiscoveryMediaType.series,
      title: title,
      year: year,
      tvdbId: tvdb,
    );

void main() {
  test('the recorded 4.0.0.748 records carry no TMDB id', () {
    for (final name in ['series', 'series_lookup']) {
      expect(
        _recorded(name).any((record) => record.containsKey('tmdbId')),
        isFalse,
      );
    }
  });

  group('on Sonarr 4.0.0.748', () {
    test(
      'Add takes the one result of a TMDB lookup when its title and year match',
      () async {
        final server = _Old(
          known: {
            'tmdb:777': [70919],
          },
        );
        final harness = Harness(server: server);

        final found = await findForAdd(
          harness.lookup,
          _entry('Redacted 299', 2001),
        );

        final candidate = (found as AddFound).candidate;
        expect(candidate.externalIds.tvdbId, 70919);
        expect(candidate.externalIds.tmdbId, isNull);
        expect(candidate.sourceByInstance, isNotEmpty);
        expect(server.writes, isEmpty);
      },
    );

    test('Add falls back to the title and year when the TMDB lookup finds '
        'nothing', () async {
      final server = _Old(
        known: {
          'Redacted 299': [70919, 71547],
        },
      );
      final harness = Harness(server: server);

      final found = await findForAdd(
        harness.lookup,
        _entry('Redacted 299', 2001),
      );

      expect((found as AddFound).candidate.externalIds.tvdbId, 70919);
      expect(
        [for (final request in server.requests) request.query['term']?.single],
        ['tmdb:777', 'Redacted 299'],
      );
    });

    test('Add says plainly that nothing was found', () async {
      final harness = Harness(server: _Old());

      final found = await findForAdd(
        harness.lookup,
        _entry('Not In Sonarr', 2020),
      );

      expect((found as AddMissing).failure, isA<NotFound>());
    });

    test('Add does not take a lone result that is another show', () async {
      final server = _Old(
        known: {
          'tmdb:777': [70919],
        },
      );
      final harness = Harness(server: server);

      final found = await findForAdd(
        harness.lookup,
        _entry('Nothing Like It', 2020),
      );

      expect(found, isA<AddMissing>());
      expect(
        [for (final request in server.requests) request.query['term']?.single],
        ['tmdb:777', 'Nothing Like It'],
      );
    });

    test(
      'Add hands several matches of one title and year to the user',
      () async {
        final server = _Old(
          known: {
            'Redacted 299': [70919],
          },
          twice: true,
        );
        final harness = Harness(server: server);

        final found = await findForAdd(
          harness.lookup,
          _entry('Redacted 299', 2001),
        );

        expect((found as AddAmbiguous).term, 'Redacted 299');
      },
    );

    test('the library filter holds a show by its title and year', () async {
      final harness = Harness(server: _Old());
      final library = libraryOfSeries(await ok(harness.library.list()));

      expect(library.holdings.tmdbIds, isEmpty);
      expect(library.holdings.holds(_entry('Redacted 4', 2010)), isTrue);
      expect(
        library.holdings.holds(_entry('Redacted-258', 1998, tmdb: 5)),
        isTrue,
      );
      expect(library.holdings.holds(_entry('Redacted 4', 1980)), isFalse);
      expect(library.holdings.holds(_entry('Redacted 299', 2001)), isFalse);
      expect(
        library.holdings.holds(_entry('Other', 2010, tvdb: 170551)),
        isTrue,
      );
    });

    test('Because you have gets its seeds from titles', () async {
      final harness = Harness(server: _Old());
      final library = libraryOfSeries(await ok(harness.library.list()));

      final picked = pickSeeds(library.seeds);

      expect(picked, hasLength(5));
      expect(picked.every((seed) => seed.tmdbId == null), isTrue);
      expect(picked.every((seed) => seed.year != null), isTrue);
    });
  });
}

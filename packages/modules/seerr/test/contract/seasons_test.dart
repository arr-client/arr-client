import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/src/adapters/seasons.dart';

import 'support.dart';

FakeSeerr _server({
  Map<String, Object?>? media,
  Map<String, Object?> settings = const {},
}) {
  final series = recorded('tv');
  return FakeSeerr()
    ..set('GET api/v1/tv/1100', json({...series, 'mediaInfo': ?media}))
    ..set(
      'GET api/v1/settings/public',
      json({...publicSettings(), ...settings}),
    );
}

Future<SeasonChoices> _seasons(FakeSeerr http, {bool is4k = false}) async =>
    valueOf(
      await SeerrSeasonAdapter(contextOf(http)).seasons(1100, is4k: is4k),
    );

Map<String, Object?> _media({
  List<(int, int, int)> seasons = const [],
  List<(int, bool, List<int>)> requests = const [],
}) => {
  'id': 10,
  'seasons': [
    for (final (number, status, status4k) in seasons)
      {'seasonNumber': number, 'status': status, 'status4k': status4k},
  ],
  'requests': [
    for (final (status, is4k, numbers) in requests)
      {
        'status': status,
        'is4k': is4k,
        'seasons': [
          for (final number in numbers) {'seasonNumber': number},
        ],
      },
  ],
};

Map<int, bool> _open(SeasonChoices choices) => {
  for (final season in choices.seasons) season.number: season.isOpen,
};

void main() {
  test('reads the recorded series and leaves out specials', () async {
    final http = _server();

    final choices = await _seasons(http);

    expect(_open(choices), {1: false, 2: false});
    expect(choices.seasons.every((season) => season.requested), isTrue);
    expect(choices.seasons.map((season) => season.episodeCount), [22, 22]);
    expect(choices.mayChoose, isTrue);
    expect(http.writes, isEmpty);
  });

  test('keeps the variants apart', () async {
    final choices = await _seasons(_server(), is4k: true);

    expect(_open(choices), {1: true, 2: true});
  });

  test('offers specials and single seasons as the server says', () async {
    final choices = await _seasons(
      _server(
        settings: {
          'enableSpecialEpisodes': true,
          'partialRequestsEnabled': false,
        },
      ),
    );

    expect(choices.seasons.map((season) => season.number), [0, 1, 2]);
    expect(choices.seasons.every((season) => season.inAll), isTrue);
    expect(choices.mayChoose, isFalse);
  });

  group('without the setting for specials, as Overseerr', () {
    FakeSeerr overseerr({required bool partial}) => _server()
      ..set(
        'GET api/v1/settings/public',
        json(
          {...publicSettings(), 'partialRequestsEnabled': partial}
            ..remove('enableSpecialEpisodes'),
        ),
      );

    test('offers specials singly, apart from all seasons', () async {
      final choices = await _seasons(overseerr(partial: true));

      expect(
        [for (final season in choices.seasons) (season.number, season.inAll)],
        [(0, false), (1, true), (2, true)],
      );
    });

    test('leaves specials out where seasons go together', () async {
      final choices = await _seasons(overseerr(partial: false));

      expect(choices.seasons.map((season) => season.number), [1, 2]);
    });
  });

  test('reads the air date of each season from the series read', () async {
    final http = _server();

    final choices = await _seasons(http);

    expect(choices.seasons.map((season) => season.airDate), [
      DateTime(2005, 9, 19),
      DateTime(2006, 9, 18),
    ]);
    expect(http.reads('tv/1100'), hasLength(1));
    expect(http.reads('tv/1100/season/1'), isEmpty);
  });

  test('reads a leap day and refuses a day that does not exist', () async {
    final http = _server();
    http.set(
      'GET api/v1/tv/1100',
      json({
        ...recorded('tv'),
        'mediaInfo': null,
        'seasons': [
          for (final (number, airDate) in <(int, String)>[
            (1, '2024-02-29'),
            (2, '2023-02-29'),
            (3, '2100-02-29'),
            (4, '2000-02-29'),
          ])
            {'seasonNumber': number, 'episodeCount': 3, 'airDate': airDate},
        ],
      }),
    );

    final choices = await _seasons(http);

    expect(choices.seasons.map((season) => season.airDate), [
      DateTime(2024, 2, 29),
      null,
      null,
      DateTime(2000, 2, 29),
    ]);
  });

  test(
    'reads the air date of every season of the recorded 2.7.3 series',
    () async {
      final http = FakeSeerr(product: Product.jellyseerr)
        ..set('GET api/v1/tv/1100', json(recorded('tv', Product.jellyseerr)))
        ..set('GET api/v1/settings/public', json(publicSettings()));

      final choices = valueOf(
        await SeerrSeasonAdapter(contextOf(http)).seasons(1100, is4k: false),
      );

      expect(choices.seasons.map((season) => season.airDate), [
        DateTime(2016, 7, 15),
        DateTime(2017, 10, 27),
        DateTime(2019, 7, 4),
        DateTime(2022, 5, 27),
        DateTime(2025, 11, 26),
      ]);
    },
  );

  test('keeps only a whole calendar day as an air date', () async {
    final http = _server();
    http.set(
      'GET api/v1/tv/1100',
      json({
        ...recorded('tv'),
        'mediaInfo': null,
        'seasons': [
          for (final (number, airDate) in <(int, Object?)>[
            (1, '2024-05-01T00:00:00.000Z'),
            (2, '2024-13-45'),
            (3, '2024'),
            (4, 'soon'),
            (5, null),
            (6, 20240501),
            (7, '2024-02-30'),
          ])
            {'seasonNumber': number, 'episodeCount': 3, 'airDate': airDate},
        ],
      }),
    );

    final choices = await _seasons(http);

    expect(choices.seasons.map((season) => season.airDate), [
      DateTime(2024, 5, 1),
      null,
      null,
      null,
      null,
      null,
      null,
    ]);
  });

  test('leaves out a season without episodes', () async {
    final http = _server();
    http.set(
      'GET api/v1/tv/1100',
      json({
        ...recorded('tv'),
        'mediaInfo': null,
        'seasons': [
          {'seasonNumber': 1, 'episodeCount': 22},
          {'seasonNumber': 2, 'episodeCount': 0},
        ],
      }),
    );

    expect(_open(await _seasons(http)), {1: true});
  });

  test('a season is open again after its request is over', () async {
    final choices = await _seasons(
      _server(
        media: _media(
          requests: [
            (3, false, [1]),
            (5, false, [2]),
          ],
        ),
      ),
    );

    expect(_open(choices), {1: true, 2: true});
  });

  test('a season on the server is not open, a removed one is', () async {
    final choices = await _seasons(
      _server(media: _media(seasons: [(1, 5, 1), (2, 7, 5)])),
    );

    expect(_open(choices), {1: false, 2: true});
    expect(choices.seasons.first.availability, Availability.available);
  });

  test('a series the server does not know has every season open', () async {
    final http = _server();
    http.set(
      'GET api/v1/tv/1100',
      json({...recorded('tv'), 'mediaInfo': null}),
    );

    expect(_open(await _seasons(http)), {1: true, 2: true});
  });

  test('says that an answer without seasons cannot be read', () async {
    final http = _server()..set('GET api/v1/tv/1100', json({'id': 1100}));

    final answer = await SeerrSeasonAdapter(contextOf(http))
        .seasons(1100, is4k: false);

    expect(failureOf(answer), isA<MalformedResponse>());
  });
}

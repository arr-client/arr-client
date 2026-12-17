import 'package:bazarr/src/models/bazarr_records.dart';
import 'package:bazarr/src/screens/season_view.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../contract/support.dart';

SubtitleTitle _episode(
  int id, {
  Object? season = 1,
  List<Object?>? missing,
  Object? path = '/redacted/file.mkv',
}) {
  final record = records('episodes_series_1').first;
  record['sonarrEpisodeId'] = id;
  record['episode'] = id;
  if (season == null) {
    record.remove('season');
  } else {
    record['season'] = season;
  }
  if (missing != null) record['missing_subtitles'] = missing;
  record['path'] = path;
  return episodeTitle(record);
}

const _plain = {
  'name': 'English',
  'code2': 'en',
  'code3': 'eng',
  'forced': false,
  'hi': false,
};

const _forced = {
  'name': 'Italian',
  'code2': 'it',
  'code3': 'ita',
  'forced': true,
  'hi': false,
};

List<int?> _seasons(List<SeasonGroup> groups) => [
  for (final group in groups) group.season,
];

void main() {
  test('orders seasons lowest first, with the specials first', () {
    expect(seasonOrder, SeasonOrder.lowestFirst);
    final groups = groupBySeason([
      _episode(1, season: 3),
      _episode(2, season: 0),
      _episode(3, season: 1),
    ]);
    expect(_seasons(groups), [0, 1, 3]);
  });

  test('keeps a gap between seasons as no group at all', () {
    final groups = groupBySeason([
      _episode(1, season: 5),
      _episode(2, season: 1),
      _episode(3, season: 5),
    ]);
    expect(_seasons(groups), [1, 5]);
    expect(groups.last.episodes.map((e) => e.media.episodeId), [1, 3]);
  });

  test('can put the newest season first', () {
    final groups = groupBySeason([
      _episode(1, season: 0),
      _episode(2, season: 2),
      _episode(3, season: 1),
    ], order: SeasonOrder.newestFirst);
    expect(_seasons(groups), [2, 1, 0]);
  });

  test('puts episodes with no season in a last group of their own', () {
    final groups = groupBySeason([
      _episode(1, season: null),
      _episode(2, season: 1),
      _episode(3, season: null),
    ]);
    expect(_seasons(groups), [1, null]);
    expect(groups.last.episodes, hasLength(2));
  });

  test('reads one season from the recorded series of every version', () {
    for (final version in versions) {
      final episodes = [
        for (final record in records('episodes_series_1', version))
          episodeTitle(record),
      ];
      final groups = groupBySeason(episodes);
      expect(_seasons(groups), [1], reason: version);
      expect(groups.single.total, 4, reason: version);
    }
  });

  test('counts what each season lacks from its episodes alone', () {
    final group = groupBySeason([
      _episode(1, missing: [_plain]),
      _episode(2, missing: [_forced]),
      _episode(3, missing: const []),
      _episode(4, missing: const [], path: null),
    ]).single;
    expect(group.missing, 1);
    expect(group.extrasOnly, 1);
    expect(group.complete, 1);
    expect(group.noFile, 1);
    expect(group.total, 4);
    expect(group.state, EpisodeState.missing);
  });

  test('is complete only when nothing is lacking and a file exists', () {
    final complete = groupBySeason([
      _episode(1, missing: const []),
      _episode(2, missing: const [], path: null),
    ]).single;
    expect(complete.state, EpisodeState.complete);
    expect(complete.collapsedByDefault, isTrue);

    final none = groupBySeason([_episode(1, missing: const [], path: null)])
        .single;
    expect(none.state, EpisodeState.noFile);
    expect(none.collapsedByDefault, isFalse);

    final extras = groupBySeason([
      _episode(1, missing: [_forced]),
    ]).single;
    expect(extras.state, EpisodeState.extrasOnly);
    expect(extras.collapsedByDefault, isFalse);
  });

  test('says no file only when the server sends an empty path, not when it sends none', () {
    expect(
      episodeStateOf(_episode(1, missing: [_plain], path: null)),
      EpisodeState.noFile,
    );
    expect(
      episodeStateOf(_episode(1, missing: [_plain])),
      EpisodeState.missing,
    );
    final record = records('episodes_series_1').first..remove('path');
    expect(episodeTitle(record).hasVideoFile, isNull);
    expect(episodeStateOf(episodeTitle(record)), EpisodeState.missing);
  });

  test('missing only drops complete episodes, seasons and no-file ones', () {
    final episodes = [
      _episode(1, season: 1, missing: const []),
      _episode(2, season: 2, missing: [_plain]),
      _episode(3, season: 2, missing: const [], path: null),
      _episode(4, season: 3, missing: [_forced]),
    ];
    final groups = groupBySeason(episodes, missingOnly: true);
    expect(_seasons(groups), [2, 3]);
    expect(groups.first.total, 1);
    expect(hiddenByFilter(episodes), 2);
  });

  test('missing only with nothing missing leaves no group', () {
    final episodes = [_episode(1, missing: const [])];
    expect(groupBySeason(episodes, missingOnly: true), isEmpty);
    expect(hiddenByFilter(episodes), 1);
  });
}

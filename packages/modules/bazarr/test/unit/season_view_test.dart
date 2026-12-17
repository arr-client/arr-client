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
  test('orders seasons newest first, as the Sonarr series screen does', () {
    expect(seasonOrder, SeasonOrder.newestFirst);
    final groups = groupBySeason([
      _episode(1, season: 3),
      _episode(2, season: 0),
      _episode(3, season: 1),
    ]);
    expect(_seasons(groups), [3, 1, 0]);
  });

  test('keeps a gap between seasons as no group at all', () {
    final groups = groupBySeason([
      _episode(1, season: 5),
      _episode(2, season: 1),
      _episode(3, season: 5),
    ]);
    expect(_seasons(groups), [5, 1]);
    expect(groups.first.episodes.map((e) => e.media.episodeId), [1, 3]);
  });

  test('can put the lowest season first', () {
    final groups = groupBySeason([
      _episode(1, season: 0),
      _episode(2, season: 2),
      _episode(3, season: 1),
    ], order: SeasonOrder.lowestFirst);
    expect(_seasons(groups), [0, 1, 2]);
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
    expect(_seasons(groups), [3, 2]);
    expect(groups.first.total, 1);
    expect(hiddenByFilter(episodes), 2);
  });

  test('a series with no profile has no complete season and no need', () {
    final episodes = [
      _episode(1, missing: const []),
      _episode(2, missing: [_plain]),
    ];
    final group = groupBySeason(episodes, hasProfile: false).single;
    expect(group.state, EpisodeState.noProfile);
    expect(group.noProfile, 2);
    expect(group.complete, 0);
    expect(group.collapsedByDefault, isFalse);
    expect(
      groupBySeason(episodes, missingOnly: true, hasProfile: false),
      isEmpty,
    );
    expect(hiddenByFilter(episodes, hasProfile: false), 2);
  });

  test('an unread profile is not complete and does not collapse', () {
    final episodes = [_episode(1, missing: const [])];
    final group = groupBySeason(episodes, hasProfile: null).single;
    expect(group.state, EpisodeState.profileUnknown);
    expect(group.complete, 0);
    expect(group.collapsedByDefault, isFalse);
    expect(
      groupBySeason(episodes, missingOnly: true, hasProfile: null),
      isEmpty,
    );
    final lacking = [
      _episode(2, missing: [_plain]),
    ];
    expect(
      groupBySeason(lacking, hasProfile: null).single.state,
      EpisodeState.missing,
    );
  });

  test('reads monitored from the episode and keeps unmonitored apart', () {
    final record = records('episodes_series_1').first;
    expect(episodeTitle(record).monitored, isTrue);
    record['monitored'] = false;
    record['missing_subtitles'] = [_plain];
    final title = episodeTitle(record);
    expect(episodeStateOf(title), EpisodeState.unmonitored);
    final group = SeasonGroup(1, [title]);
    expect(group.state, EpisodeState.unmonitored);
    expect(group.missing, 0);
    expect(group.collapsedByDefault, isFalse);
    expect(groupBySeason([title], missingOnly: true), isEmpty);
  });

  test('missing only with nothing missing leaves no group', () {
    final episodes = [_episode(1, missing: const [])];
    expect(groupBySeason(episodes, missingOnly: true), isEmpty);
    expect(hiddenByFilter(episodes), 1);
  });
}

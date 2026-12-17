library;

import 'package:core/core.dart';

import 'wanted_view.dart';

enum SeasonOrder { lowestFirst, newestFirst }

const seasonOrder = SeasonOrder.newestFirst;

enum EpisodeState {
  complete,
  missing,
  extrasOnly,
  noFile,
  unmonitored,
  noProfile,
  profileUnknown,
}

EpisodeState episodeStateOf(SubtitleTitle episode, {bool? hasProfile = true}) {
  if (hasProfile == false) return EpisodeState.noProfile;
  if (episode.hasVideoFile == false) return EpisodeState.noFile;
  if (episode.monitored == false) return EpisodeState.unmonitored;
  return switch (missingKindOf(episode.missing)) {
    WantedKind.none =>
      hasProfile == null ? EpisodeState.profileUnknown : EpisodeState.complete,
    WantedKind.missing => EpisodeState.missing,
    WantedKind.extrasOnly => EpisodeState.extrasOnly,
  };
}

bool needsSubtitles(EpisodeState state) =>
    state == EpisodeState.missing || state == EpisodeState.extrasOnly;

final class SeasonGroup {
  SeasonGroup(this.season, this.episodes, {bool? hasProfile = true})
    : states = [
        for (final episode in episodes)
          episodeStateOf(episode, hasProfile: hasProfile),
      ];

  final int? season;

  final List<SubtitleTitle> episodes;

  final List<EpisodeState> states;

  int get total => episodes.length;

  int count(EpisodeState state) =>
      states.where((value) => value == state).length;

  int get complete => count(EpisodeState.complete);

  int get missing => count(EpisodeState.missing);

  int get extrasOnly => count(EpisodeState.extrasOnly);

  int get noFile => count(EpisodeState.noFile);

  int get unmonitored => count(EpisodeState.unmonitored);

  int get noProfile => count(EpisodeState.noProfile);

  int get profileUnknown => count(EpisodeState.profileUnknown);

  EpisodeState get state {
    if (missing > 0) return EpisodeState.missing;
    if (extrasOnly > 0) return EpisodeState.extrasOnly;
    if (noProfile > 0) return EpisodeState.noProfile;
    if (profileUnknown > 0) return EpisodeState.profileUnknown;
    if (complete > 0) return EpisodeState.complete;
    return unmonitored > 0 ? EpisodeState.unmonitored : EpisodeState.noFile;
  }

  bool get collapsedByDefault => state == EpisodeState.complete;
}

List<SeasonGroup> groupBySeason(
  List<SubtitleTitle> episodes, {
  SeasonOrder order = seasonOrder,
  bool missingOnly = false,
  bool? hasProfile = true,
}) {
  final bySeason = <int?, List<SubtitleTitle>>{};
  for (final episode in episodes) {
    if (missingOnly &&
        !needsSubtitles(episodeStateOf(episode, hasProfile: hasProfile))) {
      continue;
    }
    bySeason.putIfAbsent(episode.season, () => []).add(episode);
  }
  final numbers = bySeason.keys.whereType<int>().toList()..sort();
  final ordered = switch (order) {
    SeasonOrder.lowestFirst => numbers,
    SeasonOrder.newestFirst => numbers.reversed.toList(),
  };
  return [
    for (final number in ordered)
      SeasonGroup(number, bySeason[number]!, hasProfile: hasProfile),
    if (bySeason[null] case final other?)
      SeasonGroup(null, other, hasProfile: hasProfile),
  ];
}

int hiddenByFilter(List<SubtitleTitle> episodes, {bool? hasProfile = true}) =>
    episodes
        .where(
          (episode) =>
              !needsSubtitles(episodeStateOf(episode, hasProfile: hasProfile)),
        )
        .length;

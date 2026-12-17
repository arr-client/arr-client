library;

import 'package:core/core.dart';

import 'wanted_view.dart';

enum SeasonOrder { lowestFirst, newestFirst }

const seasonOrder = SeasonOrder.lowestFirst;

enum EpisodeState { complete, missing, extrasOnly, noFile }

EpisodeState episodeStateOf(SubtitleTitle episode) {
  if (episode.hasVideoFile == false) return EpisodeState.noFile;
  return switch (missingKindOf(episode.missing)) {
    WantedKind.none => EpisodeState.complete,
    WantedKind.missing => EpisodeState.missing,
    WantedKind.extrasOnly => EpisodeState.extrasOnly,
  };
}

bool needsSubtitles(EpisodeState state) =>
    state == EpisodeState.missing || state == EpisodeState.extrasOnly;

final class SeasonGroup {
  SeasonGroup(this.season, this.episodes)
    : states = [for (final episode in episodes) episodeStateOf(episode)];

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

  EpisodeState get state {
    if (missing > 0) return EpisodeState.missing;
    if (extrasOnly > 0) return EpisodeState.extrasOnly;
    return complete > 0 ? EpisodeState.complete : EpisodeState.noFile;
  }

  bool get collapsedByDefault => state == EpisodeState.complete;
}

List<SeasonGroup> groupBySeason(
  List<SubtitleTitle> episodes, {
  SeasonOrder order = seasonOrder,
  bool missingOnly = false,
}) {
  final bySeason = <int?, List<SubtitleTitle>>{};
  for (final episode in episodes) {
    if (missingOnly && !needsSubtitles(episodeStateOf(episode))) continue;
    bySeason.putIfAbsent(episode.season, () => []).add(episode);
  }
  final numbers = bySeason.keys.whereType<int>().toList()..sort();
  final ordered = switch (order) {
    SeasonOrder.lowestFirst => numbers,
    SeasonOrder.newestFirst => numbers.reversed.toList(),
  };
  return [
    for (final number in ordered) SeasonGroup(number, bySeason[number]!),
    if (bySeason[null] case final other?) SeasonGroup(null, other),
  ];
}

int hiddenByFilter(List<SubtitleTitle> episodes) => episodes
    .where((episode) => !needsSubtitles(episodeStateOf(episode)))
    .length;

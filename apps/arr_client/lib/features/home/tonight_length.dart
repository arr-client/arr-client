library;

import 'package:core/core.dart';

import 'explore_data.dart';

enum TonightLength { any, short, long, episodes }

const tonightShortEpisodeBelow = 30;

Duration? tonightRuntimeOf(LibraryItem item) => switch (item) {
  Movie() => runtimeOf(item),
  Series(:final runtime) when runtime != null && runtime > Duration.zero =>
    runtime,
  _ => null,
};

String? tonightGenreOf(LibraryItem item) {
  for (final genre in genresOf(item)) {
    final shown = genre.trim();
    if (shown.isNotEmpty) return shown;
  }
  return null;
}

bool tonightLengthAdmits(LibraryItem item, TonightLength length) {
  switch (length) {
    case TonightLength.any:
      return true;
    case TonightLength.short:
      return item is Movie && lengthOf(item) == ExploreLength.short;
    case TonightLength.long:
      return item is Movie && lengthOf(item) == ExploreLength.long;
    case TonightLength.episodes:
      final runtime = item is Series ? tonightRuntimeOf(item) : null;
      return runtime != null && runtime.inMinutes < tonightShortEpisodeBelow;
  }
}

List<TonightLength> tonightLengthChoices(Iterable<LibraryItem> items) {
  final movies = items.any((item) => item is Movie && runtimeOf(item) != null);
  final series = items.any(
    (item) => item is Series && tonightRuntimeOf(item) != null,
  );
  return [
    if (movies || series) TonightLength.any,
    if (movies) ...[TonightLength.short, TonightLength.long],
    if (series) TonightLength.episodes,
  ];
}

library;

import 'package:core/core.dart';

import '../calendar/service_answer.dart';
import 'library_suggestions.dart';

const exploreGenreLimit = 8;

const exploreMinimumTitles = 3;

const exploreShortBelow = 100;

const exploreLongAbove = 130;

enum ExploreLength { short, medium, long }

typedef ExploreTitle = ({String instanceId, LibraryItem item, DateTime readAt});

final class ExploreChoice {
  const ExploreChoice.genre(String this.genre) : length = null;

  const ExploreChoice.lengthOf(ExploreLength this.length) : genre = null;

  final String? genre;

  final ExploreLength? length;
}

final class ExploreGenre {
  const ExploreGenre({required this.name, required this.count});

  final String name;

  final int count;
}

final class ExploreLengthGroup {
  const ExploreLengthGroup({required this.length, required this.count});

  final ExploreLength length;

  final int count;
}

final class ExploreRail {
  const ExploreRail({required this.kind, required this.titles});

  final MediaKind kind;

  final List<ExploreTitle> titles;
}

final class ExploreChoices {
  const ExploreChoices({
    required this.genres,
    required this.lengths,
    this.readAt,
  });

  static const none = ExploreChoices(genres: [], lengths: []);

  final List<ExploreGenre> genres;

  final List<ExploreLengthGroup> lengths;

  final DateTime? readAt;

  bool get isEmpty => genres.isEmpty && lengths.isEmpty;
}

const exploreRailKinds = [
  MediaKind.movie,
  MediaKind.series,
  MediaKind.artist,
  MediaKind.album,
  MediaKind.book,
];

List<ExploreTitle> exploreTitles(ServiceAnswers<SavedItem>? answers) => [
  if (answers != null)
    for (final answer in answers)
      for (final saved in answer.value ?? const <SavedItem>[])
        if (exploreRailKinds.contains(saved.item.ref.kind))
          (
            instanceId: answer.instanceId,
            item: saved.item,
            readAt: saved.readAt,
          ),
];

String genreKey(String genre) => genre.trim().toLowerCase();

List<String> genresOf(LibraryItem item) => switch (item) {
  Movie(:final genres) => genres,
  Series(:final genres) => genres,
  Artist(:final genres) => genres,
  Album(:final genres) => genres,
  Book(:final genres) => genres,
  _ => const [],
};

Duration? runtimeOf(LibraryItem item) => switch (item) {
  Movie(:final runtime) when runtime != null && runtime > Duration.zero =>
    runtime,
  _ => null,
};

ExploreLength? lengthOf(LibraryItem item) {
  final runtime = runtimeOf(item);
  if (runtime == null) return null;
  final minutes = runtime.inMinutes;
  if (minutes < exploreShortBelow) return ExploreLength.short;
  if (minutes > exploreLongAbove) return ExploreLength.long;
  return ExploreLength.medium;
}

(MediaKind, String, int?) _identity(LibraryItem item) =>
    (item.ref.kind, item.title.trim().toLowerCase(), item.year);

List<ExploreTitle> _distinct(Iterable<ExploreTitle> titles) {
  final seen = <(MediaKind, String, int?)>{};
  return [
    for (final title in titles)
      if (seen.add(_identity(title.item))) title,
  ];
}

int _byTitle(ExploreTitle a, ExploreTitle b) {
  final byName = a.item.sortTitle.toLowerCase().compareTo(
    b.item.sortTitle.toLowerCase(),
  );
  if (byName != 0) return byName;
  final byService = a.instanceId.compareTo(b.instanceId);
  if (byService != 0) return byService;
  return a.item.ref.remoteId.compareTo(b.item.ref.remoteId);
}

List<ExploreTitle> _ordered(Iterable<ExploreTitle> titles) =>
    _distinct([...titles]..sort(_byTitle));

List<ExploreGenre> exploreGenres(List<ExploreTitle> titles) {
  final held = <String, List<ExploreTitle>>{};
  final spellings = <String, Map<String, int>>{};
  for (final title in _ordered(titles)) {
    final keys = <String>{};
    for (final genre in genresOf(title.item)) {
      final key = genreKey(genre);
      if (key.isEmpty || !keys.add(key)) continue;
      held.putIfAbsent(key, () => []).add(title);
      final shown = genre.trim();
      final counts = spellings.putIfAbsent(key, () => {});
      counts[shown] = (counts[shown] ?? 0) + 1;
    }
  }
  final found = <ExploreGenre>[];
  for (final MapEntry(:key, :value) in held.entries) {
    if (value.length < exploreMinimumTitles) continue;
    final choices = spellings[key]!.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.compareTo(b.key);
      });
    found.add(ExploreGenre(name: choices.first.key, count: value.length));
  }
  found.sort((a, b) {
    final byCount = b.count.compareTo(a.count);
    if (byCount != 0) return byCount;
    return genreKey(a.name).compareTo(genreKey(b.name));
  });
  return found.take(exploreGenreLimit).toList();
}

List<ExploreLengthGroup> exploreLengths(List<ExploreTitle> titles) {
  final counts = {for (final length in ExploreLength.values) length: 0};
  for (final title in _ordered(titles)) {
    final length = lengthOf(title.item);
    if (length != null) counts[length] = counts[length]! + 1;
  }
  return [
    for (final length in ExploreLength.values)
      if (counts[length]! >= exploreMinimumTitles)
        ExploreLengthGroup(length: length, count: counts[length]!),
  ];
}

DateTime? oldestRead(Iterable<ExploreTitle> titles) {
  DateTime? oldest;
  for (final title in titles) {
    if (oldest == null || title.readAt.isBefore(oldest)) {
      oldest = title.readAt;
    }
  }
  return oldest;
}

ExploreChoices exploreChoices(ServiceAnswers<SavedItem>? answers) {
  final titles = exploreTitles(answers);
  if (titles.isEmpty) return ExploreChoices.none;
  final genres = exploreGenres(titles);
  final lengths = exploreLengths(titles);
  if (genres.isEmpty && lengths.isEmpty) return ExploreChoices.none;
  return ExploreChoices(
    genres: genres,
    lengths: lengths,
    readAt: oldestRead(titles),
  );
}

bool _matches(ExploreTitle title, ExploreChoice choice) {
  final genre = choice.genre;
  if (genre != null) {
    final wanted = genreKey(genre);
    return genresOf(title.item).any((found) => genreKey(found) == wanted);
  }
  return lengthOf(title.item) == choice.length;
}

List<ExploreRail> exploreRails(
  List<ExploreTitle> titles,
  ExploreChoice choice,
) {
  final matching = _ordered([
    for (final title in titles)
      if (_matches(title, choice)) title,
  ]);
  return [
    for (final kind in exploreRailKinds)
      if (matching.any((title) => title.item.ref.kind == kind))
        ExploreRail(
          kind: kind,
          titles: [
            for (final title in matching)
              if (title.item.ref.kind == kind) title,
          ],
        ),
  ];
}

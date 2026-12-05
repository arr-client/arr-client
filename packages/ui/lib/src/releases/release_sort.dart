library;

import 'package:core/core.dart';

import '../format/server_text.dart';
import 'release_text.dart';

enum ReleaseSort {
  server(ascendingFirst: true),

  score(ascendingFirst: false),

  seeders(ascendingFirst: false),

  size(ascendingFirst: false),

  age(ascendingFirst: true),

  title(ascendingFirst: true),

  indexer(ascendingFirst: true),

  quality(ascendingFirst: false),

  rejections(ascendingFirst: true);

  const ReleaseSort({required this.ascendingFirst});

  final bool ascendingFirst;
}

List<Release> sortReleases(
  List<Release> releases,
  ReleaseSort sort, {
  required bool ascending,
}) {
  if (sort == ReleaseSort.server) return releases;
  Comparable<Object>? value(Release release) => switch (sort) {
    ReleaseSort.server => null,
    ReleaseSort.score => release.score,
    ReleaseSort.seeders => release.seeders,
    ReleaseSort.size => release.size > 0 ? release.size : null,
    ReleaseSort.age => release.ageHours,
    ReleaseSort.title => serverText(release.title)?.toLowerCase(),
    ReleaseSort.indexer => releaseIndexerName(release)?.toLowerCase(),
    ReleaseSort.quality => release.qualityWeight,
    ReleaseSort.rejections => release.rejections.length,
  };
  final sign = ascending ? 1 : -1;
  final places = List.generate(releases.length, (place) => place)
    ..sort((a, b) {
      final order = switch ((value(releases[a]), value(releases[b]))) {
        (null, null) => 0,
        (null, _) => 1,
        (_, null) => -1,
        (final left?, final right?) => sign * Comparable.compare(left, right),
      };
      return order != 0 ? order : a.compareTo(b);
    });
  return [for (final place in places) releases[place]];
}

import '../models/library_item.dart';
import 'discovery_logic.dart';
import 'discovery_shelf.dart';

typedef DiscoverLibrary = ({
  DiscoveryHoldings holdings,
  List<DiscoverySeed> seeds,
});

DiscoverLibrary libraryOfSeries(List<LibraryItem> items) {
  final series = items.whereType<Series>().toList();
  final newestFirst = [...series]
    ..sort((a, b) {
      if (a.monitored != b.monitored) return a.monitored ? -1 : 1;
      final byAdded = (b.addedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
          .compareTo(a.addedAt ?? DateTime.fromMillisecondsSinceEpoch(0));
      return byAdded != 0 ? byAdded : a.sortTitle.compareTo(b.sortTitle);
    });
  final titles = <String, Set<int?>>{};
  for (final item in series) {
    titles.putIfAbsent(normalizedTitle(item.title), () => {}).add(item.year);
  }
  return (
    holdings: DiscoveryHoldings(
      titles: titles,
      tmdbIds: {for (final item in series) ?item.ids.tmdb},
      tvdbIds: {for (final item in series) ?item.ids.tvdb},
    ),
    seeds: [
      for (final item in newestFirst)
        DiscoverySeed(
          title: item.title,
          tmdbId: item.ids.tmdb,
          tvdbId: item.ids.tvdb,
          year: item.year,
        ),
    ],
  );
}

DiscoverLibrary libraryOfMovies(List<LibraryItem> items) {
  final movies = items.whereType<Movie>().toList();
  final newestFirst = [...movies]
    ..sort((a, b) {
      if (a.monitored != b.monitored) return a.monitored ? -1 : 1;
      final byAdded = (b.addedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
          .compareTo(a.addedAt ?? DateTime.fromMillisecondsSinceEpoch(0));
      return byAdded != 0 ? byAdded : a.sortTitle.compareTo(b.sortTitle);
    });
  final titles = <String, Set<int?>>{};
  for (final item in movies) {
    titles.putIfAbsent(normalizedTitle(item.title), () => {}).add(item.year);
  }
  return (
    holdings: DiscoveryHoldings(
      titles: titles,
      tmdbIds: {for (final item in movies) ?item.ids.tmdb},
    ),
    seeds: [
      for (final item in newestFirst)
        DiscoverySeed(
          title: item.title,
          tmdbId: item.ids.tmdb,
          year: item.year,
        ),
    ],
  );
}

library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

const genreChipLimit = 24;

const moreAlbumLimit = 20;

typedef MusicLibrary = ({List<Artist> artists, DateTime? staleSince});

typedef Genre = ({String name, int count});

typedef MoreAlbums = ({List<Album> shown, int total});

final musicLibraryProvider = FutureProvider.autoDispose
    .family<Result<MusicLibrary, ServiceFailure>, String>((
      ref,
      instanceId,
    ) async {
      final library = ref
          .watch(scopeProvider)
          ?.instance(instanceId)
          ?.capability(CapabilityKind.library);
      if (library == null) return const Err(NotFound());
      try {
        switch (await library.list()) {
          case Ok(:final value):
            return Ok((
              artists: value.whereType<Artist>().toList(),
              staleSince: null,
            ));
          case Err(:final error):
            if (await library.cachedList() case Ok(
              value: Cached(:final value, :final fetchedAt),
            )) {
              return Ok((
                artists: value.whereType<Artist>().toList(),
                staleSince: fetchedAt,
              ));
            }
            return Err(error);
        }
      } on Object {
        return const Err(MalformedResponse());
      }
    });

final unmonitoredAlbumsProvider = FutureProvider.autoDispose
    .family<Result<List<Album>, ServiceFailure>, String>((
      ref,
      instanceId,
    ) async {
      final library = ref
          .watch(scopeProvider)
          ?.instance(instanceId)
          ?.capability(CapabilityKind.library);
      if (library is! UnmonitoredAlbums) return const Ok([]);
      try {
        return await library.unmonitoredAlbums();
      } on Object {
        return const Err(MalformedResponse());
      }
    });

String _key(String genre) => genre.trim().toLowerCase();

List<Genre> genresOf(Iterable<Artist> artists) {
  final names = <String, String>{};
  final counts = <String, int>{};
  for (final artist in artists) {
    final seen = <String>{};
    for (final genre in artist.genres) {
      final key = _key(genre);
      if (key.isEmpty || !seen.add(key)) continue;
      names.putIfAbsent(key, () => genre.trim());
      counts.update(key, (count) => count + 1, ifAbsent: () => 1);
    }
  }
  final genres =
      [
        for (final entry in counts.entries)
          (name: names[entry.key]!, count: entry.value),
      ]..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        return byCount != 0
            ? byCount
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
  return genres;
}

List<Artist> artistsOfGenre(Iterable<Artist> artists, String genre) {
  final wanted = _key(genre);
  return [
    for (final artist in artists)
      if (artist.genres.any((name) => _key(name) == wanted)) artist,
  ]..sort(
    (a, b) => a.sortTitle.toLowerCase().compareTo(b.sortTitle.toLowerCase()),
  );
}

MoreAlbums moreFromFollowed(
  Iterable<Album> albums,
  Iterable<Artist> artists, {
  int limit = moreAlbumLimit,
}) {
  final followed = {
    for (final artist in artists)
      if (artist.monitored) artist.ref,
  };
  final kept =
      [
        for (final album in albums)
          if (!album.monitored &&
              album.parent != null &&
              followed.contains(album.parent))
            album,
      ]..sort((a, b) {
        final left = a.releaseDate;
        final right = b.releaseDate;
        if (left == null || right == null) {
          if (left == null && right == null) return a.title.compareTo(b.title);
          return left == null ? 1 : -1;
        }
        final byDate = right.compareTo(left);
        return byDate != 0 ? byDate : a.title.compareTo(b.title);
      });
  return (shown: kept.take(limit).toList(), total: kept.length);
}

library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

const genreChipLimit = 24;

const moreAlbumLimit = 20;

const latelyDays = 90;

const genreCoverCount = 3;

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

Set<ItemRef> _followed(Iterable<Artist> artists) => {
  for (final artist in artists)
    if (artist.monitored) artist.ref,
};

List<MediaImage> _coverOf(Artist artist) => artist.images;

bool _hasPicture(Artist artist) => _coverOf(artist).any(
  (image) =>
      image.type == MediaImageType.poster ||
      image.type == MediaImageType.cover ||
      image.type == MediaImageType.headshot,
);

List<List<MediaImage>> genreCovers(Iterable<Artist> artists, String genre) {
  final of = artistsOfGenre(artists, genre).where(_hasPicture).toList()
    ..sort((a, b) {
      final left = a.addedAt;
      final right = b.addedAt;
      if (left != null && right != null) {
        final byDate = right.compareTo(left);
        if (byDate != 0) return byDate;
      } else if (left != null) {
        return -1;
      } else if (right != null) {
        return 1;
      }
      return 0;
    });
  return [for (final artist in of.take(genreCoverCount)) _coverOf(artist)];
}

int _dayNumber(DateTime instant) =>
    instant.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

MoreAlbums releasedLately(
  Iterable<Album> albums,
  Iterable<Artist> artists,
  DateTime today, {
  int limit = moreAlbumLimit,
}) {
  final followed = _followed(artists);
  final seen = <int>{};
  final fresh = <(Album, int)>[];
  for (final album in albums) {
    final release = album.releaseDate;
    final parent = album.parent;
    if (album.monitored ||
        release == null ||
        parent == null ||
        !followed.contains(parent)) {
      continue;
    }
    final age = _dayNumber(today) - _dayNumber(release);
    if (age < 0 || age > latelyDays) continue;
    if (!seen.add(album.ref.remoteId)) continue;
    fresh.add((album, age));
  }
  fresh.sort((a, b) {
    final byAge = a.$2.compareTo(b.$2);
    return byAge != 0 ? byAge : a.$1.title.compareTo(b.$1.title);
  });
  return (
    shown: [for (final entry in fresh.take(limit)) entry.$1],
    total: fresh.length,
  );
}

MoreAlbums moreFromFollowed(
  Iterable<Album> albums,
  Iterable<Artist> artists, {
  int limit = moreAlbumLimit,
  Iterable<Album> except = const [],
}) {
  final followed = _followed(artists);
  final skipped = {for (final album in except) album.ref.remoteId};
  final kept =
      [
        for (final album in albums)
          if (!album.monitored &&
              album.parent != null &&
              followed.contains(album.parent) &&
              !skipped.contains(album.ref.remoteId))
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

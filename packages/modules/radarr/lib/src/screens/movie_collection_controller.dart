import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import '../models/collection_record.dart';
import 'movie_detail_controller.dart';

const collectionStripLimit = 40;

const libraryStatesMaxAge = Duration(hours: 24);

final class CollectionEntry {
  const CollectionEntry({
    required this.movie,
    required this.current,
    this.movieId,
    this.state,
  });

  final CollectionMovie movie;

  final bool current;

  final int? movieId;

  final ItemState? state;
}

final class CollectionStrip {
  const CollectionStrip({
    required this.listed,
    required this.title,
    required this.entries,
    required this.total,
    this.statesOld = false,
  });

  final bool listed;

  final String title;

  final List<CollectionEntry> entries;

  final int total;

  final bool statesOld;
}

final class MovieCollectionKey {
  const MovieCollectionKey({
    required this.source,
    required this.movieTmdbId,
    required this.collectionTmdbId,
    required this.collectionTitle,
  });

  final MovieDetailSource source;

  final int? movieTmdbId;

  final int collectionTmdbId;

  final String collectionTitle;

  @override
  bool operator ==(Object other) =>
      other is MovieCollectionKey &&
      other.source == source &&
      other.movieTmdbId == movieTmdbId &&
      other.collectionTmdbId == collectionTmdbId &&
      other.collectionTitle == collectionTitle;

  @override
  int get hashCode =>
      Object.hash(source, movieTmdbId, collectionTmdbId, collectionTitle);
}

MovieCollectionKey? movieCollectionKeyOf(
  MovieDetailSource source,
  Movie movie,
) {
  final collectionTmdbId = movie.collectionTmdbId;
  final name = movie.collection;
  if (collectionTmdbId == null || name == null) return null;
  return MovieCollectionKey(
    source: source,
    movieTmdbId: movie.ids.tmdb,
    collectionTmdbId: collectionTmdbId,
    collectionTitle: name,
  );
}

final movieCollectionProvider = NotifierProvider.autoDispose
    .family<
      MovieCollectionController,
      ViewState<CollectionStrip>,
      MovieCollectionKey
    >(MovieCollectionController.new);

class MovieCollectionController extends Notifier<ViewState<CollectionStrip>> {
  MovieCollectionController(this.key);

  final MovieCollectionKey key;

  var _load = 0;

  DateTime? _fetchedAt;

  @override
  ViewState<CollectionStrip> build() {
    _load = 0;
    _fetchedAt = null;
    scheduleMicrotask(() {
      if (ref.mounted) unawaited(refresh());
    });
    return const ViewLoading();
  }

  Future<void> refresh() async {
    if (!ref.mounted) return;
    final load = ++_load;
    state = switch (state) {
      ViewError() => const ViewLoading(),
      ViewData(:final value, :final staleness?) => ViewData(
        value,
        staleness: Staleness(fetchedAt: staleness.fetchedAt),
      ),
      final other => other,
    };
    final read = await key.source.collections.collections();
    if (!ref.mounted || load != _load) return;
    switch (read) {
      case Ok(:final value):
        final (library, old) = await _library();
        if (!ref.mounted || load != _load) return;
        _fetchedAt = DateTime.now().toUtc();
        state = ViewData(_strip(value, library, old));
      case Err(:final error):
        state = switch (state) {
          ViewData(:final value) => ViewData(
            value,
            staleness: Staleness(
              fetchedAt: _fetchedAt ?? DateTime.now().toUtc(),
              failure: error,
            ),
          ),
          _ => ViewError(error),
        };
    }
  }

  Future<(Map<int, Movie>, bool)> _library() async {
    final cached = await key.source.library.cachedList();
    return switch (cached) {
      Ok(value: Cached(:final value, :final fetchedAt)) => (
        <int, Movie>{
          for (final item in value)
            if (item is Movie && item.ids.tmdb != null) item.ids.tmdb!: item,
        },
        DateTime.now().toUtc().difference(fetchedAt) > libraryStatesMaxAge,
      ),
      _ => (const <int, Movie>{}, false),
    };
  }

  CollectionStrip _strip(
    List<MovieCollection> collections,
    Map<int, Movie> library,
    bool old,
  ) {
    final collection = collections
        .where((entry) => entry.tmdbId == key.collectionTmdbId)
        .firstOrNull;
    if (collection == null) {
      return CollectionStrip(
        listed: false,
        title: key.collectionTitle,
        entries: const [],
        total: 0,
      );
    }
    return CollectionStrip(
      listed: true,
      title: collection.title,
      total: collection.movies.length,
      statesOld: old,
      entries: [
        for (final movie in _shown(collection.movies))
          _entry(movie, old ? null : library[movie.tmdbId], library),
      ],
    );
  }

  List<CollectionMovie> _shown(List<CollectionMovie> movies) {
    final first = movies.take(collectionStripLimit).toList();
    final at = movies.indexWhere((movie) => movie.tmdbId == key.movieTmdbId);
    if (at < collectionStripLimit) return first;
    return [...first.take(collectionStripLimit - 1), movies[at]];
  }

  CollectionEntry _entry(
    CollectionMovie movie,
    Movie? known,
    Map<int, Movie> library,
  ) {
    final current = movie.tmdbId == key.movieTmdbId;
    return CollectionEntry(
      movie: movie,
      current: current,
      movieId: current
          ? key.source.movieId
          : library[movie.tmdbId]?.ref.remoteId,
      state: current ? null : known?.state,
    );
  }
}

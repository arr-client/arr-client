import 'dart:convert';

import 'package:core/core.dart';

import '../api/radarr_api.dart';
import '../models/collection_gaps.dart';
import '../models/credit_record.dart';
import '../models/media_file_record.dart';
import '../models/movie_record.dart';
import '../movie_route.dart';
import 'collections.dart';
import 'library_ordering.dart';
import 'manage.dart';
import 'queued_movies.dart';

final class RadarrLibraryAdapter
    with RadarrLibraryWrites
    implements
        LibraryOrdering,
        RenameGated,
        MovieCollectionsEntry,
        MovieCollectionGaps {
  RadarrLibraryAdapter(this._api, this._context);

  final RadarrApi _api;
  final InstanceContext _context;

  @override
  RadarrApi get api => _api;

  @override
  InstanceContext get context => _context;

  @override
  MediaKind get itemKind => MediaKind.movie;

  @override
  List<MonitorOption> get monitorOptions => const [];

  @override
  List<String> get sortFields => radarrSortFields;

  @override
  List<String> get quickFilters => radarrQuickFilters;

  @override
  LibraryFact? fact(String field, LibraryItem item, LibraryNames names) =>
      radarrFact(field, item, names);

  @override
  bool matches(String filter, LibraryItem item) => radarrMatches(filter, item);

  @override
  List<String> get facetFields => radarrFacetFields;

  @override
  Set<String> facet(String field, LibraryItem item) => radarrFacet(field, item);

  @override
  ServiceResult<List<LibraryItem>> list() async {
    final List<JsonObject> records;
    switch (await _api.movies()) {
      case Ok(:final value):
        records = value;
      case Err(:final error):
        return Err(error);
    }
    final Map<int, QueueEffect> queued;
    switch (await queuedMovies(_api)) {
      case Ok(:final value):
        queued = value;
      case Err(:final error):
        return Err(error);
    }
    final fetchedAt = DateTime.now().toUtc();
    final fetched = _decode(
      () => [for (final record in records) _fetched(record, queued, fetchedAt)],
    );
    switch (fetched) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        await _context.cache.replace(MediaKind.movie, [
          for (final (_, entry) in value) entry,
        ]);
        return Ok([for (final (movie, _) in value) movie]);
    }
  }

  @override
  ServiceResult<LibraryItem> item(ItemRef ref) async {
    final JsonObject record;
    switch (await _api.movie(ref.remoteId)) {
      case Ok(:final value):
        record = value;
      case Err(:final error):
        if (error is NotFound) {
          await _context.cache.remove(MediaKind.movie, ref.remoteId);
        }
        return Err(error);
    }
    final Map<int, QueueEffect> queued;
    switch (await queuedMovies(_api)) {
      case Ok(:final value):
        queued = value;
      case Err(:final error):
        return Err(error);
    }
    switch (_decode(() => _fetched(record, queued, DateTime.now().toUtc()))) {
      case Err(:final error):
        return Err(error);
      case Ok(value: (final movie, final entry)):
        await _context.cache.put(entry);
        return Ok(movie);
    }
  }

  @override
  ServiceResult<List<LibraryItem>> children(ItemRef parent) async =>
      const Ok([]);

  @override
  ServiceResult<Cached<List<LibraryItem>>?> cachedList() async {
    final snapshot = await _context.cache.read(MediaKind.movie);
    if (snapshot == null) return const Ok(null);
    return _decode(
      () => Cached([
        for (final entry in snapshot.entries) _cached(entry),
      ], fetchedAt: snapshot.fetchedAt),
    );
  }

  @override
  ServiceResult<Cached<LibraryItem>?> cachedItem(ItemRef ref) async {
    final entry = await _context.cache.entry(MediaKind.movie, ref.remoteId);
    if (entry == null) return const Ok(null);
    return _decode(() => Cached(_cached(entry), fetchedAt: entry.fetchedAt));
  }

  @override
  ServiceResult<Cached<List<LibraryItem>>?> cachedChildren(
    ItemRef parent,
  ) async => const Ok(null);

  @override
  ServiceResult<List<MediaFile>> files(ItemRef ref) async =>
      switch (await _api.movieFiles(ref.remoteId)) {
        Ok(:final value) => _decode(() => value.map(readMediaFile).toList()),
        Err(:final error) => Err(error),
      };

  @override
  ServiceResult<List<ServerOption>> options() async {
    final result = await _api.options();
    if (result case Ok(:final value)) {
      await _context.cache.replaceOptions(value);
    }
    return result;
  }

  @override
  ServiceResult<Cached<List<ServerOption>>?> cachedOptions() async =>
      Ok(await _context.cache.readOptions());

  @override
  ServiceResult<List<Credit>> credits(ItemRef ref) async =>
      switch (await _api.credits(ref.remoteId)) {
        Ok(:final value) => _decode(() => value.map(readCredit).toList()),
        Err(:final error) => Err(error),
      };

  @override
  ServiceResult<List<CollectionGap>> unfinishedCollections() async =>
      switch (await RadarrCollections(_api).collections()) {
        Ok(:final value) => Ok(collectionGaps(value)),
        Err(:final error) => Err(error),
      };

  @override
  ModuleRoute get collectionsRoute =>
      ModuleRoute(instanceId: _context.instance.id, path: collectionsPath);

  @override
  ModuleRoute detailRoute(ItemRef ref) => ModuleRoute(
    instanceId: ref.instanceId,
    path: movieDetailPath(ref.remoteId),
  );

  (Movie, CacheEntry) _fetched(
    JsonObject record,
    Map<int, QueueEffect> queued,
    DateTime fetchedAt,
  ) {
    final movie = readMovie(
      record,
      instanceId: _context.instance.id,
      state: movieState(
        record,
        queue: queued[record['id']] ?? QueueEffect.none,
      ),
    );
    return (
      movie,
      CacheEntry(
        instanceId: movie.ref.instanceId,
        kind: movie.ref.kind,
        remoteId: movie.ref.remoteId,
        sortTitle: movie.sortTitle,
        state: movie.state,
        monitored: movie.monitored,
        qualityProfileId: movie.qualityProfileId,
        tagIds: movie.tagIds.toList(),
        addedAt: movie.addedAt,
        rawJson: jsonEncode(record),
        fetchedAt: fetchedAt,
      ),
    );
  }

  Movie _cached(CacheEntry entry) => switch (jsonDecode(entry.rawJson)) {
    final JsonObject record => readMovie(
      record,
      instanceId: entry.instanceId,
      state: entry.state,
    ),
    _ => throw const FormatException('Not an object'),
  };
}

Result<T, ServiceFailure> _decode<T>(T Function() read) {
  try {
    return Ok(read());
  } on FormatException {
    return const Err(MalformedResponse());
  }
}

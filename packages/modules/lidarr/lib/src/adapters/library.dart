library;

import 'dart:convert';

import 'package:core/core.dart';

import '../api/lidarr_api.dart';
import '../lidarr_routes.dart';
import '../models/json_fields.dart';
import '../models/library_record.dart';
import '../models/media_record.dart';
import 'library_ordering.dart';
import 'manage.dart';
import 'monitor_options.dart';
import 'queued_albums.dart';

final class LidarrLibraryAdapter
    implements
        LibraryOrdering,
        RenameGated,
        AlbumTypeStatistics,
        UnmonitoredAlbums {
  LidarrLibraryAdapter(this._api, this._cache)
    : _writes = LidarrLibraryWrites(_api, _cache);

  final LidarrApi _api;
  final CacheScope _cache;
  final LidarrLibraryWrites _writes;

  @override
  MediaKind get itemKind => MediaKind.artist;

  @override
  List<String> get sortFields => lidarrSortFields;

  @override
  List<String> get quickFilters => lidarrQuickFilters;

  @override
  LibraryFact? fact(String field, LibraryItem item, LibraryNames names) =>
      lidarrFact(field, item, names);

  @override
  bool matches(String filter, LibraryItem item) => lidarrMatches(filter, item);

  @override
  List<String> get facetFields => lidarrFacetFields;

  @override
  Set<String> facet(String field, LibraryItem item) => lidarrFacet(field, item);

  @override
  List<MonitorOption> get monitorOptions => lidarrMonitorOptions;

  @override
  ServiceResult<List<AlbumTypeCount>> albumTypeCounts() async =>
      switch (await _api.albumTypeCounts()) {
        Ok(:final value) => Ok([
          for (final MapEntry(:key, :value) in value.entries)
            AlbumTypeCount(type: key, count: value),
        ]),
        Err(:final error) => Err(error),
      };

  @override
  ServiceResult<List<Album>> unmonitoredAlbums() async {
    final List<JsonObject> records;
    switch (await _api.allAlbums()) {
      case Ok(:final value):
        records = value;
      case Err(:final error):
        return Err(error);
    }
    return _reading(() async {
      final now = DateTime.now().toUtc();
      return [
        for (final record in records)
          if (record['monitored'] != true)
            _album(
              record,
              artistName: embeddedArtistName(record),
              queue: QueueEffect.none,
              now: now,
            ).$1,
      ];
    });
  }

  @override
  ServiceResult<List<LibraryItem>> list() async {
    final List<JsonObject> records;
    switch (await _api.artists()) {
      case Ok(:final value):
        records = value;
      case Err(:final error):
        return Err(error);
    }
    final List<QueueItem> queue;
    switch (await _queue()) {
      case Ok(:final value):
        queue = value;
      case Err(:final error):
        return Err(error);
    }
    final effects = artistEffects(queue);
    return _reading(() async {
      final now = DateTime.now().toUtc();
      final items = <LibraryItem>[];
      final entries = <CacheEntry>[];
      for (final record in records) {
        final (artist, entry) = _artist(
          record,
          queue:
              effects[_api.artistRef(requireInt(record, 'id'))] ??
              QueueEffect.none,
          now: now,
        );
        items.add(artist);
        entries.add(entry);
      }
      await _cache.replace(MediaKind.artist, entries);
      return items;
    });
  }

  @override
  ServiceResult<LibraryItem> item(ItemRef ref) => switch (ref.kind) {
    MediaKind.artist => _oneArtist(ref),
    MediaKind.album => _oneAlbum(ref),
    _ => throw _notOfThisRead(ref),
  };

  @override
  ServiceResult<List<LibraryItem>> children(ItemRef parent) =>
      switch (parent.kind) {
        MediaKind.artist => _albums(parent),
        MediaKind.album => _tracks(parent),
        _ => throw _notOfThisRead(parent),
      };

  @override
  ServiceResult<Cached<List<LibraryItem>>?> cachedList() => _reading(() async {
    final snapshot = await _cache.read(MediaKind.artist);
    if (snapshot == null) return null;
    return Cached([
      for (final entry in snapshot.entries) _cachedArtist(entry),
    ], fetchedAt: snapshot.fetchedAt);
  });

  @override
  ServiceResult<Cached<LibraryItem>?> cachedItem(ItemRef ref) {
    if (ref.kind != MediaKind.artist && ref.kind != MediaKind.album) {
      throw _notOfThisRead(ref);
    }
    return _reading(() async {
      final entry = await _cache.entry(ref.kind, ref.remoteId);
      if (entry == null) return null;
      return Cached(
        entry.kind == MediaKind.artist
            ? _cachedArtist(entry)
            : _cachedAlbum(entry),
        fetchedAt: entry.fetchedAt,
      );
    });
  }

  @override
  ServiceResult<Cached<List<LibraryItem>>?> cachedChildren(ItemRef parent) {
    final kind = switch (parent.kind) {
      MediaKind.artist => MediaKind.album,
      MediaKind.album => MediaKind.track,
      _ => throw _notOfThisRead(parent),
    };
    return _reading(() async {
      final snapshot = await _cache.read(kind, parentRemoteId: parent.remoteId);
      if (snapshot == null) return null;
      final List<LibraryItem> items;
      if (kind == MediaKind.album) {
        items = [for (final entry in snapshot.entries) _cachedAlbum(entry)];
      } else {
        final album = await _cache.entry(MediaKind.album, parent.remoteId);
        final title = album == null
            ? null
            : optionalText(_decode(album), 'title');
        items = [
          for (final entry in snapshot.entries)
            _cachedTrack(entry, parent, title),
        ];
      }
      return Cached(items, fetchedAt: snapshot.fetchedAt);
    });
  }

  @override
  ServiceResult<List<MediaFile>> files(ItemRef ref) {
    final read = switch (ref.kind) {
      MediaKind.artist => _api.artistFiles,
      MediaKind.album => _api.albumFiles,
      _ => throw _notOfThisRead(ref),
    };
    return _files(ref, read(ref.remoteId));
  }

  @override
  ServiceResult<List<ServerOption>> options() async {
    final result = await _api.options();
    if (result case Ok(:final value)) await _cache.replaceOptions(value);
    return result;
  }

  @override
  ServiceResult<Cached<List<ServerOption>>?> cachedOptions() async =>
      Ok(await _cache.readOptions());

  @override
  ServiceResult<List<Credit>> credits(ItemRef ref) async => const Ok([]);

  @override
  ServiceResult<void> setMonitored(MediaTarget target, bool monitored) =>
      _writes.setMonitored(target, monitored);

  @override
  ServiceResult<void> applyMonitorOption(ItemRef ref, String optionId) =>
      _writes.applyMonitorOption(ref, optionId);

  @override
  ServiceResult<void> edit(ItemRef ref, ItemEdit changes) =>
      _writes.edit(ref, changes);

  @override
  ServiceResult<void> bulkEdit(List<ItemRef> refs, BulkEdit changes) =>
      _writes.bulkEdit(refs, changes);

  @override
  ServiceResult<void> delete(
    ItemRef ref, {
    required bool deleteFiles,
    required bool addImportExclusion,
  }) => _writes.delete(
    ref,
    deleteFiles: deleteFiles,
    addImportExclusion: addImportExclusion,
  );

  @override
  ServiceResult<void> deleteFile(MediaFile file) => _writes.deleteFile(file);

  @override
  List<MonitorOption> get bulkMonitorOptions => lidarrMonitorOptions;

  @override
  ServiceResult<void> bulkMonitoring(List<ItemRef> refs, String optionId) =>
      _writes.bulkMonitoring(refs, optionId);

  @override
  ServiceResult<void> renamingAllowed() => _writes.renamingAllowed();

  @override
  ServiceResult<void> bulkRename(List<ItemRef> refs) =>
      _writes.bulkRename(refs);

  @override
  ServiceResult<void> bulkDelete(
    List<ItemRef> refs, {
    required bool deleteFiles,
    required bool addImportExclusion,
  }) => _writes.bulkDelete(
    refs,
    deleteFiles: deleteFiles,
    addImportExclusion: addImportExclusion,
  );

  @override
  ModuleRoute detailRoute(ItemRef ref) => itemRoute(ref);

  ServiceResult<List<MediaFile>> _files(
    ItemRef ref,
    ServiceResult<List<JsonObject>> answer,
  ) async => switch (await answer) {
    Ok(:final value) => _reading(() async => value.map(readFile).toList()),
    Err(:final error) => _gone(ref, error),
  };

  ServiceResult<LibraryItem> _oneArtist(ItemRef ref) async {
    final JsonObject record;
    switch (await _api.artist(ref.remoteId)) {
      case Ok(:final value):
        record = value;
      case Err(:final error):
        return _gone(ref, error);
    }
    final List<QueueItem> queue;
    switch (await _queue()) {
      case Ok(:final value):
        queue = value;
      case Err(:final error):
        return Err(error);
    }
    return _reading(() async {
      final (artist, entry) = _artist(
        record,
        queue: QueueEffect.ofAll(queue.where((item) => item.parent == ref)),
        now: DateTime.now().toUtc(),
      );
      await _cache.put(entry);
      return artist;
    });
  }

  ServiceResult<LibraryItem> _oneAlbum(ItemRef ref) async {
    final JsonObject record;
    switch (await _api.album(ref.remoteId)) {
      case Ok(:final value):
        record = value;
      case Err(:final error):
        return _gone(ref, error);
    }
    final List<QueueItem> queue;
    switch (await _queue()) {
      case Ok(:final value):
        queue = value;
      case Err(:final error):
        return Err(error);
    }
    return _reading(() async {
      final (album, entry) = _album(
        record,
        artistName: embeddedArtistName(record),
        queue: QueueEffect.ofAll(queue.where((item) => item.itemRef == ref)),
        now: DateTime.now().toUtc(),
      );
      await _cache.put(entry);
      return album;
    });
  }

  ServiceResult<List<LibraryItem>> _albums(ItemRef parent) async {
    final id = parent.remoteId;
    final List<JsonObject> records;
    switch (await _api.albums(id)) {
      case Ok(:final value):
        records = value;
      case Err(:final error):
        return Err(error);
    }
    final JsonObject artist;
    switch (await _api.artist(id)) {
      case Ok(:final value):
        artist = value;
      case Err(:final error):
        return _gone(parent, error);
    }
    final List<QueueItem> queue;
    switch (await _queue()) {
      case Ok(:final value):
        queue = value;
      case Err(:final error):
        return Err(error);
    }
    return _reading(() => _keepAlbums(parent, artist, records, queue));
  }

  Future<List<LibraryItem>> _keepAlbums(
    ItemRef parent,
    JsonObject artist,
    List<JsonObject> records,
    List<QueueItem> queue,
  ) async {
    final effects = albumEffects(queue);
    final now = DateTime.now().toUtc();
    final (read, artistEntry) = _artist(
      artist,
      queue: QueueEffect.ofAll(queue.where((item) => item.parent == parent)),
      now: now,
    );
    final items = <LibraryItem>[];
    final entries = <CacheEntry>[];
    for (final record in records) {
      final (album, entry) = _album(
        record,
        artistName: read.title,
        queue:
            effects[_api.albumRef(requireInt(record, 'id'))] ??
            QueueEffect.none,
        now: now,
      );
      items.add(album);
      entries.add(entry);
    }
    await _cache.put(artistEntry);
    await _cache.replace(
      MediaKind.album,
      entries,
      parentRemoteId: parent.remoteId,
    );
    return items;
  }

  ServiceResult<List<LibraryItem>> _tracks(ItemRef parent) async {
    final id = parent.remoteId;
    final List<JsonObject> records;
    switch (await _api.tracks(id)) {
      case Ok(:final value):
        records = value;
      case Err(:final error):
        return Err(error);
    }
    final JsonObject album;
    switch (await _api.album(id)) {
      case Ok(:final value):
        album = value;
      case Err(:final error):
        return _gone(parent, error);
    }
    final List<QueueItem> queue;
    switch (await _queue()) {
      case Ok(:final value):
        queue = value;
      case Err(:final error):
        return Err(error);
    }
    final List<JsonObject> files;
    switch (await _api.albumFiles(id)) {
      case Ok(:final value):
        files = value;
      case Err(:final error):
        return _gone(parent, error);
    }
    return _reading(() => _keepTracks(parent, album, records, files, queue));
  }

  Future<List<LibraryItem>> _keepTracks(
    ItemRef parent,
    JsonObject album,
    List<JsonObject> records,
    List<JsonObject> files,
    List<QueueItem> queue,
  ) async {
    final queued = QueueEffect.ofAll(
      queue.where((item) => item.itemRef == parent),
    );
    final fileById = {for (final file in files) file['id']: file};
    final now = DateTime.now().toUtc();
    final (read, albumEntry) = _album(
      album,
      artistName: embeddedArtistName(album),
      queue: queued,
      now: now,
    );
    final items = <LibraryItem>[];
    final entries = <CacheEntry>[];
    for (final listed in records) {
      final record = switch (fileById[listed['trackFileId']]) {
        final file? => {...listed, 'trackFile': file},
        null => listed,
      };
      final track = readTrack(
        record,
        ref: _api.trackRef(requireInt(record, 'id')),
        album: parent,
        albumTitle: read.title,
        monitored: read.monitored,
        state: trackState(record, album: album, queue: queued, now: now),
      );
      items.add(track);
      entries.add(_entry(track, record, now: now));
    }
    await _cache.put(albumEntry);
    await _cache.replace(
      MediaKind.track,
      entries,
      parentRemoteId: parent.remoteId,
    );
    return items;
  }

  ServiceResult<List<QueueItem>> _queue() async => switch (await _api.queue()) {
    Err(error: NotFound()) => const Err(ServerError(statusCode: 404)),
    final result => result,
  };

  (Artist, CacheEntry) _artist(
    JsonObject record, {
    required QueueEffect queue,
    required DateTime now,
  }) {
    final artist = readArtist(
      record,
      _api.artistRef(requireInt(record, 'id')),
      artistState(record, queue: queue, now: now),
    );
    return (artist, _entry(artist, record, now: now));
  }

  (Album, CacheEntry) _album(
    JsonObject record, {
    required String? artistName,
    required QueueEffect queue,
    required DateTime now,
  }) {
    final album = readAlbum(
      record,
      ref: _api.albumRef(requireInt(record, 'id')),
      artist: _api.artistRef(requireInt(record, 'artistId')),
      artistName: artistName,
      state: albumState(record, queue: queue, now: now),
    );
    return (album, _entry(album, record, now: now));
  }

  CacheEntry _entry(
    LibraryItem item,
    JsonObject record, {
    required DateTime now,
  }) => CacheEntry(
    instanceId: item.ref.instanceId,
    kind: item.ref.kind,
    remoteId: item.ref.remoteId,
    parentRemoteId: item.parent?.remoteId,
    sortTitle: item.sortTitle,
    state: item.state,
    monitored: item.monitored,
    qualityProfileId: item.qualityProfileId,
    tagIds: item.tagIds.toList(),
    addedAt: item.addedAt,
    rawJson: jsonEncode(record),
    fetchedAt: now,
  );

  Artist _cachedArtist(CacheEntry entry) =>
      readArtist(_decode(entry), _api.artistRef(entry.remoteId), entry.state);

  Album _cachedAlbum(CacheEntry entry) {
    final record = _decode(entry);
    return readAlbum(
      record,
      ref: _api.albumRef(entry.remoteId),
      artist: _api.artistRef(
        entry.parentRemoteId ?? requireInt(record, 'artistId'),
      ),
      artistName: embeddedArtistName(record),
      state: entry.state,
    );
  }

  Track _cachedTrack(CacheEntry entry, ItemRef album, String? albumTitle) =>
      readTrack(
        _decode(entry),
        ref: _api.trackRef(entry.remoteId),
        album: album,
        albumTitle: albumTitle,
        monitored: entry.monitored,
        state: entry.state,
      );

  JsonObject _decode(CacheEntry entry) => asObject(jsonDecode(entry.rawJson));

  Future<Result<T, ServiceFailure>> _gone<T>(
    ItemRef ref,
    ServiceFailure failure,
  ) async {
    if (failure is NotFound) await _cache.remove(ref.kind, ref.remoteId);
    return Err(failure);
  }
}

ArgumentError _notOfThisRead(ItemRef ref) =>
    ArgumentError.value(ref.kind, 'kind', 'not an item of this read');

Future<Result<T, ServiceFailure>> _reading<T>(Future<T> Function() read) async {
  try {
    return Ok(await read());
  } on FormatException {
    return const Err(MalformedResponse());
  }
}

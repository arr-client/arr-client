library;

import 'dart:convert';

import 'package:core/core.dart';

import '../api/sonarr_api.dart';
import '../models/episode_record.dart';
import '../models/json_fields.dart';
import '../models/media_record.dart';
import '../models/series_record.dart';
import '../sonarr_routes.dart';
import 'library_ordering.dart';
import 'manage.dart';
import 'monitor_options.dart';

final class SonarrLibraryAdapter implements LibraryOrdering, RenameGated {
  SonarrLibraryAdapter(this._api, this._cache);

  final SonarrApi _api;
  final CacheScope _cache;
  late final _writes = SonarrLibraryWrites(_api, _cache);

  @override
  MediaKind get itemKind => MediaKind.series;

  @override
  List<String> get sortFields => sonarrSortFields;

  @override
  List<String> get quickFilters => sonarrQuickFilters;

  @override
  LibraryFact? fact(String field, LibraryItem item, LibraryNames names) =>
      sonarrFact(field, item, names);

  @override
  bool matches(String filter, LibraryItem item) => sonarrMatches(filter, item);

  @override
  List<String> get facetFields => sonarrFacetFields;

  @override
  Set<String> facet(String field, LibraryItem item) => sonarrFacet(field, item);

  @override
  List<MonitorOption> get monitorOptions => sonarrMonitorOptions;

  @override
  ServiceResult<List<LibraryItem>> list() async {
    final List<JsonObject> records;
    switch (await _api.allSeries()) {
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
    final effects = QueueEffect.byId(queue, (item) => item.parent?.remoteId);
    return _reading(() async {
      final now = DateTime.now().toUtc();
      final items = <LibraryItem>[];
      final entries = <CacheEntry>[];
      for (final record in records) {
        final (series, entry) = _series(
          record,
          queue: effects[record['id']] ?? QueueEffect.none,
          now: now,
        );
        items.add(series);
        entries.add(entry);
      }
      await _cache.replace(MediaKind.series, entries);
      return items;
    });
  }

  @override
  ServiceResult<LibraryItem> item(ItemRef ref) => switch (ref.kind) {
    MediaKind.series => _oneSeries(ref),
    MediaKind.episode => _oneEpisode(ref),
    _ => throw _notOfSonarr(ref),
  };

  @override
  ServiceResult<List<LibraryItem>> children(ItemRef parent) async {
    if (parent.kind != MediaKind.series) throw _notOfSonarr(parent);
    final id = parent.remoteId;
    final List<JsonObject> records;
    switch (await _api.episodes(id)) {
      case Ok(:final value):
        records = value;
      case Err(:final error):
        return Err(error);
    }
    final JsonObject series;
    switch (await _api.series(id)) {
      case Ok(:final value):
        series = value;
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
    return _reading(() => _keepEpisodes(parent, series, records, queue));
  }

  Future<List<LibraryItem>> _keepEpisodes(
    ItemRef parent,
    JsonObject series,
    List<JsonObject> records,
    List<QueueItem> queue,
  ) async {
    final effects = QueueEffect.byId(queue, (item) => item.itemRef?.remoteId);
    final progress = _queueProgress(queue);
    final now = DateTime.now().toUtc();
    final (read, seriesEntry) = _series(
      series,
      queue: QueueEffect.ofAll(queue.where((item) => item.parent == parent)),
      now: now,
    );
    final items = <LibraryItem>[];
    final entries = <CacheEntry>[];
    for (final record in records) {
      final (episode, entry) = _episode(
        record,
        series: parent,
        seriesTitle: read.title,
        seriesType: read.seriesType,
        queue: effects[record['id']] ?? QueueEffect.none,
        now: now,
        usesSceneNumbering: series['useSceneNumbering'] == true,
        queueProgress: progress[record['id']],
      );
      items.add(episode);
      entries.add(entry);
    }
    await _cache.put(seriesEntry);
    await _cache.replace(
      MediaKind.episode,
      entries,
      parentRemoteId: parent.remoteId,
    );
    return items;
  }

  @override
  ServiceResult<Cached<List<LibraryItem>>?> cachedList() => _reading(() async {
    final snapshot = await _cache.read(MediaKind.series);
    if (snapshot == null) return null;
    return Cached([
      for (final entry in snapshot.entries) _cachedSeries(entry),
    ], fetchedAt: snapshot.fetchedAt);
  });

  @override
  ServiceResult<Cached<LibraryItem>?> cachedItem(ItemRef ref) {
    if (ref.kind != MediaKind.series && ref.kind != MediaKind.episode) {
      throw _notOfSonarr(ref);
    }
    return _reading(() async {
      final entry = await _cache.entry(ref.kind, ref.remoteId);
      if (entry == null) return null;
      final LibraryItem item;
      if (entry.kind == MediaKind.series) {
        item = _cachedSeries(entry);
      } else {
        final record = _decode(entry);
        final series = record['series'] is JsonObject
            ? asObject(record['series'])
            : await _cachedSeriesRecord(entry.parentRemoteId);
        item = _cachedEpisode(
          entry,
          record,
          series == null ? null : optionalText(series, 'title'),
          series == null ? null : readSeriesType(series['seriesType']),
          series?['useSceneNumbering'] == true,
        );
      }
      return Cached(item, fetchedAt: entry.fetchedAt);
    });
  }

  @override
  ServiceResult<Cached<List<LibraryItem>>?> cachedChildren(ItemRef parent) {
    if (parent.kind != MediaKind.series) throw _notOfSonarr(parent);
    return _reading(() async {
      final snapshot = await _cache.read(
        MediaKind.episode,
        parentRemoteId: parent.remoteId,
      );
      if (snapshot == null) return null;
      final series = await _cachedSeriesRecord(parent.remoteId);
      final title = series == null ? null : optionalText(series, 'title');
      final type = series == null ? null : readSeriesType(series['seriesType']);
      return Cached([
        for (final entry in snapshot.entries)
          _cachedEpisode(
            entry,
            _decode(entry),
            title,
            type,
            series?['useSceneNumbering'] == true,
          ),
      ], fetchedAt: snapshot.fetchedAt);
    });
  }

  @override
  ServiceResult<List<MediaFile>> files(ItemRef ref) async {
    switch (ref.kind) {
      case MediaKind.series:
        return switch (await _api.episodeFiles(ref.remoteId)) {
          Ok(:final value) => _reading(
            () async => value.map(readFile).toList(),
          ),
          Err(:final error) => _gone(ref, error),
        };
      case MediaKind.episode:
        return switch (await _api.episode(ref.remoteId, withSeries: false)) {
          Ok(:final value) => _reading(
            () async => [
              if (value['episodeFile'] case final JsonObject file)
                readFile(file),
            ],
          ),
          Err(:final error) => _gone(ref, error),
        };
      default:
        throw _notOfSonarr(ref);
    }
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
  List<MonitorOption> get bulkMonitorOptions => sonarrMonitorOptions;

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
  ServiceResult<void> deleteFile(MediaFile file) => _writes.deleteFile(file);

  @override
  ModuleRoute detailRoute(ItemRef ref) => itemRoute(ref);

  ServiceResult<LibraryItem> _oneSeries(ItemRef ref) async {
    final JsonObject record;
    switch (await _api.series(ref.remoteId)) {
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
      final (series, entry) = _series(
        record,
        queue: QueueEffect.ofAll(queue.where((item) => item.parent == ref)),
        now: DateTime.now().toUtc(),
      );
      await _cache.put(entry);
      return series;
    });
  }

  ServiceResult<LibraryItem> _oneEpisode(ItemRef ref) async {
    final JsonObject record;
    switch (await _api.episode(ref.remoteId)) {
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
      final (episode, entry) = _episode(
        record,
        series: _api.seriesRef(requireInt(record, 'seriesId')),
        seriesTitle: switch (record['series']) {
          {'title': final String title} => title,
          _ => null,
        },
        queue: QueueEffect.ofAll(queue.where((item) => item.itemRef == ref)),
        now: DateTime.now().toUtc(),
        queueProgress: _queueProgress(queue)[ref.remoteId],
      );
      await _cache.put(entry);
      return episode;
    });
  }

  Map<int, double> _queueProgress(List<QueueItem> queue) {
    final progress = <int, double>{};
    for (final item in queue) {
      final id = item.itemRef?.remoteId;
      if (id == null || QueueEffect.of(item) != QueueEffect.downloading) {
        continue;
      }
      final best = progress[id];
      if (best == null || item.progress > best) progress[id] = item.progress;
    }
    return progress;
  }

  ServiceResult<List<QueueItem>> _queue() async => switch (await _api.queue()) {
    Err(error: NotFound()) => const Err(ServerError(statusCode: 404)),
    final result => result,
  };

  (Series, CacheEntry) _series(
    JsonObject record, {
    required QueueEffect queue,
    required DateTime now,
  }) {
    final id = requireInt(record, 'id');
    final series = readSeries(
      record,
      _api.seriesRef(id),
      seriesState(record, queue: queue),
    );
    return (series, _entry(series, record, now: now));
  }

  (Episode, CacheEntry) _episode(
    JsonObject record, {
    required ItemRef series,
    required String? seriesTitle,
    required QueueEffect queue,
    required DateTime now,
    SeriesType? seriesType,
    bool? usesSceneNumbering,
    double? queueProgress,
  }) {
    final episode = readEpisode(
      record,
      ref: _api.episodeRef(requireInt(record, 'id')),
      series: series,
      seriesTitle: seriesTitle,
      seriesType: seriesType,
      state: episodeState(record, queue: queue, now: now),
      usesSceneNumbering: usesSceneNumbering,
      queueProgress: queueProgress,
    );
    return (episode, _entry(episode, record, now: now));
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

  Series _cachedSeries(CacheEntry entry) =>
      readSeries(_decode(entry), _api.seriesRef(entry.remoteId), entry.state);

  Episode _cachedEpisode(
    CacheEntry entry,
    JsonObject record,
    String? seriesTitle,
    SeriesType? seriesType,
    bool usesSceneNumbering,
  ) => readEpisode(
    record,
    ref: _api.episodeRef(entry.remoteId),
    series: _api.seriesRef(
      entry.parentRemoteId ?? requireInt(record, 'seriesId'),
    ),
    seriesTitle: seriesTitle,
    seriesType: seriesType,
    state: entry.state,
    usesSceneNumbering: usesSceneNumbering,
  );

  Future<JsonObject?> _cachedSeriesRecord(int? seriesId) async {
    if (seriesId == null) return null;
    final entry = await _cache.entry(MediaKind.series, seriesId);
    return entry == null ? null : _decode(entry);
  }

  JsonObject _decode(CacheEntry entry) => asObject(jsonDecode(entry.rawJson));

  Future<Result<T, ServiceFailure>> _gone<T>(
    ItemRef ref,
    ServiceFailure failure,
  ) async {
    if (failure is NotFound) await _cache.remove(ref.kind, ref.remoteId);
    return Err(failure);
  }
}

ArgumentError _notOfSonarr(ItemRef ref) =>
    ArgumentError.value(ref.kind, 'kind', 'not an item of this read');

Future<Result<T, ServiceFailure>> _reading<T>(Future<T> Function() read) async {
  try {
    return Ok(await read());
  } on FormatException {
    return const Err(MalformedResponse());
  }
}

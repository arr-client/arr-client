library;

import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../api/lidarr_api.dart';
import '../models/json_fields.dart';
import '../models/library_record.dart';
import '../models/media_record.dart';
import 'first_scan.dart';
import 'queued_albums.dart';

const _includeArtist = {
  'includeArtist': ['true'],
};

final class LidarrCalendarAdapter implements CalendarProvider {
  LidarrCalendarAdapter(this._api);

  final LidarrApi _api;

  @override
  ServiceResult<List<CalendarEvent>> events(
    DateTime from,
    DateTime to, {
    bool unmonitored = false,
  }) async => switch (await _queued(_api)) {
    Ok(:final value) => _calendar(
      queued: value,
    ).events(from, to, unmonitored: unmonitored),
    Err(:final error) => Err(error),
  };

  @override
  ServiceResult<List<ImportedItem>> recentlyAdded() =>
      _calendar().recentlyAdded();

  @override
  ServiceResult<List<ImportedItem>> importedOn(DateTime day) =>
      _calendar().importedOn(day);

  ServarrCalendar _calendar({QueueEffects queued = const {}}) =>
      ServarrCalendar(
        _api.shared,
        calendarEvents: (record) => _events(record, queued: queued),
        calendarQuery: _includeArtist,
        importTitle: _importTitle,
        importImages: _importImages,
        historyQuery: const {
          ..._includeArtist,
          'includeAlbum': ['true'],
        },
        importEvent: 'trackFileImported',
        recentReading: const RecentReading(
          items: 10,
          within: Duration(days: 7),
          maxPages: 5,
        ),
      );

  List<CalendarEvent> _events(
    JsonObject record, {
    required QueueEffects queued,
  }) {
    final id = requireInt(record, 'id');
    final released = optionalTime(record, 'releaseDate');
    if (released == null) return const [];
    return [
      CalendarEvent(
        itemRef: _api.albumRef(id),
        title: _title(embeddedArtistName(record), requireText(record, 'title')),
        date: DateTime(released.year, released.month, released.day),
        dateKind: CalendarDateKind.releaseDate,
        images: readImages(record['images']),
        state: albumState(
          {
            ...record,
            if (objectIn(record, 'artist')['monitored'] == false)
              'monitored': false,
          },
          queue: queued[_api.albumRef(id)] ?? QueueEffect.none,
          now: DateTime.now().toUtc(),
        ),
      ),
    ];
  }
}

final class LidarrWantedAdapter implements WantedControls {
  LidarrWantedAdapter(
    this._api,
    this._instanceId, {
    required bool reportsLastSearch,
  }) : sorts = [
         WantedSort.releaseDate,
         WantedSort.title,
         WantedSort.artist,
         if (reportsLastSearch) WantedSort.lastSearch,
       ];

  final LidarrApi _api;
  final String _instanceId;

  @override
  final List<WantedSort> sorts;

  @override
  Set<MediaKind> get monitorable => const {MediaKind.album};

  @override
  ServiceResult<ResultPage<LibraryItem>> missing({int page = 1}) =>
      missingBy(const WantedQuery(), page: page);

  @override
  ServiceResult<ResultPage<LibraryItem>> cutoffUnmet({int page = 1}) =>
      cutoffUnmetBy(const WantedQuery(), page: page);

  @override
  ServiceResult<ResultPage<LibraryItem>> missingBy(
    WantedQuery query, {
    int page = 1,
  }) =>
      _read(query, (wanted, extra) => wanted.missing(page: page, query: extra));

  @override
  ServiceResult<ResultPage<LibraryItem>> cutoffUnmetBy(
    WantedQuery query, {
    int page = 1,
  }) => _read(
    query,
    (wanted, extra) => wanted.cutoffUnmet(page: page, query: extra),
  );

  @override
  ServiceResult<void> setMonitored(List<ItemRef> items, bool monitored) {
    if (items.isEmpty) throw ArgumentError.value(items, 'items', 'is empty');
    for (final ref in items) {
      if (ref.instanceId != _instanceId || ref.kind != MediaKind.album) {
        throw ArgumentError.value(ref, 'items', 'not an album of this one');
      }
    }
    final ids = [for (final ref in items) ref.remoteId];
    return changeAlbumsUnlessScanning(
      _api,
      ids,
      () => _api.monitorAlbums(ids, monitored: monitored),
    );
  }

  ServiceResult<ResultPage<LibraryItem>> _read(
    WantedQuery query,
    ServiceResult<ResultPage<LibraryItem>> Function(
      ServarrWanted wanted,
      Map<String, List<String>> query,
    )
    list,
  ) async => switch (await _queued(_api)) {
    Err(:final error) => Err(error),
    Ok(value: final queued) => await list(
      ServarrWanted(
        _api.shared,
        item: (record) => _album(record, queued: queued),
        query: _includeArtist,
      ),
      {
        ..._order(query),
        'monitored': ['${query.monitored}'],
      },
    ),
  };

  Map<String, List<String>> _order(WantedQuery query) {
    final supported = sorts.contains(query.sort);
    return {
      'sortKey': [_sortKey(supported ? query.sort : WantedSort.releaseDate)],
      'sortDirection': [
        supported && query.ascending ? 'ascending' : 'descending',
      ],
    };
  }

  Album _album(JsonObject record, {required QueueEffects queued}) {
    final id = requireInt(record, 'id');
    return readAlbum(
      record,
      ref: _api.albumRef(id),
      artist: _api.artistRef(requireInt(record, 'artistId')),
      artistName: embeddedArtistName(record),
      state: albumState(
        record,
        queue: queued[_api.albumRef(id)] ?? QueueEffect.none,
        now: DateTime.now().toUtc(),
      ),
    );
  }
}

String _sortKey(WantedSort sort) => switch (sort) {
  WantedSort.title => 'albums.title',
  WantedSort.artist => 'artists.sortName',
  WantedSort.lastSearch => 'lastSearchTime',
  _ => 'releaseDate',
};

Future<Result<QueueEffects, ServiceFailure>> _queued(LidarrApi api) async =>
    switch (await api.queue()) {
      Ok(:final value) => Ok(albumEffects(value)),
      Err(error: NotFound()) => const Err(ServerError(statusCode: 404)),
      Err(:final error) => Err(error),
    };

List<MediaImage> _importImages(JsonObject record) =>
    readImages(objectIn(record, 'album')['images']);

String _importTitle(JsonObject record) {
  final album = optionalText(objectIn(record, 'album'), 'title');
  if (album == null) return optionalText(record, 'sourceTitle') ?? '';
  return _title(optionalText(objectIn(record, 'artist'), 'artistName'), album);
}

String _title(String? artist, String album) => [?artist, album].join(' - ');

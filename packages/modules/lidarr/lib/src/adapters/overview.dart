library;

import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../api/lidarr_api.dart';
import '../models/json_fields.dart';
import '../models/library_record.dart';
import '../models/media_record.dart';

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
    Ok(:final value) => _calendar(downloading: value).events(from, to),
    Err(:final error) => Err(error),
  };

  @override
  ServiceResult<List<ImportedItem>> recentlyAdded() =>
      _calendar().recentlyAdded();

  @override
  ServiceResult<List<ImportedItem>> importedOn(DateTime day) =>
      _calendar().importedOn(day);

  ServarrCalendar _calendar({Set<int> downloading = const {}}) =>
      ServarrCalendar(
        _api.shared,
        calendarEvents: (record) => _events(record, downloading: downloading),
        calendarQuery: _includeArtist,
        importTitle: _importTitle,
        importImages: _importImages,
        historyQuery: const {
          ..._includeArtist,
          'includeAlbum': ['true'],
        },
        importEvent: 'trackFileImported',
      );

  List<CalendarEvent> _events(
    JsonObject record, {
    required Set<int> downloading,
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
        state: containerState(record, downloading: downloading.contains(id)),
        images: readImages(record['images']),
      ),
    ];
  }
}

final class LidarrWantedAdapter implements WantedProvider {
  LidarrWantedAdapter(this._api);

  final LidarrApi _api;

  @override
  ServiceResult<ResultPage<LibraryItem>> missing({int page = 1}) =>
      _read((wanted) => wanted.missing(page: page));

  @override
  ServiceResult<ResultPage<LibraryItem>> cutoffUnmet({int page = 1}) =>
      _read((wanted) => wanted.cutoffUnmet(page: page));

  ServiceResult<ResultPage<LibraryItem>> _read(
    ServiceResult<ResultPage<LibraryItem>> Function(ServarrWanted wanted) list,
  ) async => switch (await _queued(_api)) {
    Err(:final error) => Err(error),
    Ok(value: final downloading) => await list(
      ServarrWanted(
        _api.shared,
        item: (record) => _album(record, downloading: downloading),
        query: const {
          ..._includeArtist,
          'sortKey': ['releaseDate'],
          'sortDirection': ['descending'],
        },
      ),
    ),
  };

  Album _album(JsonObject record, {required Set<int> downloading}) {
    final id = requireInt(record, 'id');
    return readAlbum(
      record,
      ref: _api.albumRef(id),
      artist: _api.artistRef(requireInt(record, 'artistId')),
      artistName: embeddedArtistName(record),
      state: containerState(record, downloading: downloading.contains(id)),
    );
  }
}

Future<Result<Set<int>, ServiceFailure>> _queued(LidarrApi api) async =>
    switch (await api.queue()) {
      Ok(:final value) => Ok({
        for (final item in value) ?item.itemRef?.remoteId,
      }),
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

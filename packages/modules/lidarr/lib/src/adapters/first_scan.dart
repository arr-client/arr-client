library;

import 'dart:math';

import 'package:core/core.dart';

import '../api/lidarr_api.dart';
import '../l10n/generated/lidarr_localizations.dart';
import '../models/json_fields.dart';

const _albumsPerRead = 100;

bool awaitsFirstScan(JsonObject artist) => artist['addOptions'] is JsonObject;

bool scansArtist(JsonObject command, int artistId) =>
    _isScan(command) &&
    switch (objectIn(command, 'body')['artistIds']) {
      final List<Object?> ids when ids.isNotEmpty => ids.contains(artistId),
      _ => true,
    };

NotReady stillScanning(
  JsonObject artist,
  String Function(LidarrLocalizations strings, String name) say,
) {
  final name = optionalText(artist, 'artistName') ?? '';
  return NotReady((context) => say(LidarrLocalizations.of(context), name));
}

ServiceResult<void> changeArtistsUnlessScanning(
  LidarrApi api,
  List<int> artistIds,
  ServiceResult<void> Function() write,
) => _unlessScanning(api, () async => Ok(artistIds), write);

ServiceResult<void> changeAlbumsUnlessScanning(
  LidarrApi api,
  List<int> albumIds,
  ServiceResult<void> Function() write,
) => _unlessScanning(api, () => _artistsOf(api, albumIds), write);

typedef _Scanned = ({JsonObject? waiting, JsonObject? refreshed});

ServiceResult<void> _unlessScanning(
  LidarrApi api,
  ServiceResult<List<int>> Function() artistIds,
  ServiceResult<void> Function() write,
) async {
  switch (await _waiting(api, artistIds)) {
    case Err(:final error):
      return Err(error);
    case Ok(value: (waiting: final artist?, refreshed: _)):
      return Err(
        stillScanning(
          artist,
          (strings, name) => strings.changeWhileScanning(name),
        ),
      );
    case Ok(value: (waiting: _, refreshed: final artist?)):
      return switch (await write()) {
        Err(:final error) => Err(error),
        Ok() => Err(
          stillScanning(
            artist,
            (strings, name) => strings.changeWhileRefreshing(name),
          ),
        ),
      };
    case Ok():
      return write();
  }
}

ServiceResult<_Scanned> _waiting(
  LidarrApi api,
  ServiceResult<List<int>> Function() artistIds,
) async {
  switch (await api.commands()) {
    case Err(:final error):
      return Err(_ofAList(error));
    case Ok(:final value):
      final scans = value.where(_isScan).toList();
      return scans.isEmpty
          ? const Ok((waiting: null, refreshed: null))
          : _waitingFor(api, scans, artistIds);
  }
}

ServiceResult<_Scanned> _waitingFor(
  LidarrApi api,
  List<JsonObject> scans,
  ServiceResult<List<int>> Function() artistIds,
) async {
  switch (await artistIds()) {
    case Err(:final error):
      return Err(error);
    case Ok(:final value):
      final scanned = {
        for (final id in value)
          if (scans.any((command) => scansArtist(command, id))) id,
      };
      final refreshed = {
        for (final id in scanned)
          if (scans.any(
            (command) => _isRefresh(command) && scansArtist(command, id),
          ))
            id,
      };
      return scanned.isEmpty
          ? const Ok((waiting: null, refreshed: null))
          : _firstScanned(api, scanned, refreshed);
  }
}

ServiceResult<_Scanned> _firstScanned(
  LidarrApi api,
  Set<int> ids,
  Set<int> refreshed,
) async => switch (await _artists(api, ids)) {
  Err(:final error) => Err(error),
  Ok(:final value) => Ok((
    waiting: value
        .where(
          (artist) => ids.contains(artist['id']) && awaitsFirstScan(artist),
        )
        .firstOrNull,
    refreshed: value
        .where(
          (artist) =>
              refreshed.contains(artist['id']) && !awaitsFirstScan(artist),
        )
        .firstOrNull,
  )),
};

ServiceResult<List<int>> _artistsOf(LidarrApi api, List<int> albumIds) async {
  final artistIds = <int>[];
  for (var from = 0; from < albumIds.length; from += _albumsPerRead) {
    final to = min(from + _albumsPerRead, albumIds.length);
    switch (await api.albumsById(albumIds.sublist(from, to))) {
      case Err(:final error):
        return Err(_ofAList(error));
      case Ok(:final value):
        try {
          artistIds.addAll([
            for (final album in value) requireInt(album, 'artistId'),
          ]);
        } on FormatException {
          return const Err(MalformedResponse());
        }
    }
  }
  return Ok(artistIds);
}

ServiceResult<List<JsonObject>> _artists(LidarrApi api, Set<int> ids) async {
  if (ids.length > 1) {
    return switch (await api.artists()) {
      Ok(:final value) => Ok(value),
      Err(:final error) => Err(_ofAList(error)),
    };
  }
  return switch (await api.artist(ids.single)) {
    Ok(:final value) => Ok([value]),
    Err(:final error) => Err(error),
  };
}

ServiceFailure _ofAList(ServiceFailure failure) =>
    failure is NotFound ? const ServerError(statusCode: 404) : failure;

bool _isScan(JsonObject command) =>
    (_isRefresh(command) || command['name'] == 'RescanFolders') &&
    const {'queued', 'started'}.contains(command['status']);

bool _isRefresh(JsonObject command) =>
    const {'RefreshArtist', 'BulkRefreshArtist'}.contains(command['name']);

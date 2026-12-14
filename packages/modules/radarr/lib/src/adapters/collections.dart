library;

import 'package:core/core.dart';

import '../api/radarr_api.dart';
import '../models/collection_record.dart';

final class RadarrCollections {
  RadarrCollections(this._api);

  final RadarrApi _api;

  ServiceResult<List<MovieCollection>> collections() async {
    switch (await _api.collections()) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        try {
          return Ok(readCollections(value));
        } on FormatException {
          return const Err(MalformedResponse());
        }
    }
  }

  ServiceResult<int> libraryMovieId(int tmdbId) async {
    switch (await _api.movies()) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        for (final record in value) {
          if (record['tmdbId'] == tmdbId) {
            final id = record['id'];
            if (id is int && id > 0) return Ok(id);
            return const Err(MalformedResponse());
          }
        }
        return const Err(NotFound());
    }
  }

  ServiceResult<void> setMonitored(
    int collectionId, {
    required bool monitored,
  }) {
    if (collectionId <= 0) {
      throw ArgumentError.value(collectionId, 'collectionId', 'not an id');
    }
    return _api.setCollectionsMonitored([collectionId], monitored: monitored);
  }

  ServiceResult<Command> addMissing(MovieCollection collection) {
    if (collection.id <= 0) {
      throw ArgumentError.value(collection.id, 'collection', 'not an id');
    }
    if (!collection.monitored) {
      throw StateError('Radarr adds the movies of a monitored collection only');
    }
    return _api.shared.startCommand('RefreshCollections', {
      'collectionIds': [collection.id],
    });
  }
}

import 'package:core/core.dart';

import 'package:servarr/servarr.dart';

import '../api/radarr_api.dart';

/// What the queue does to each movie that has an entry in it.
ServiceResult<Map<int, QueueEffect>> queuedMovies(RadarrApi api) async =>
    switch (await api.queue()) {
      Ok(:final value) => Ok(
        QueueEffect.byId(value, (download) => download.itemRef?.remoteId),
      ),
      // NotFound would say that what was asked for is gone.
      Err(error: NotFound()) => const Err(ServerError(statusCode: 404)),
      Err(:final error) => Err(error),
    };

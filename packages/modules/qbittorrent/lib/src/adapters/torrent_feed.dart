library;

import 'package:core/core.dart';

import '../api/qbittorrent_api.dart';
import '../l10n/texts.dart';
import '../models/torrent_store.dart';

final class TorrentFeed {
  TorrentFeed(this._api, this._logger, this.cache);

  final QbittorrentApi _api;

  final Logger _logger;

  final CacheScope cache;

  final _store = TorrentStore();

  Future<Result<TorrentSnapshot, ServiceFailure>>? _reading;

  TorrentSnapshot? get last => _store.snapshot;

  bool _tooLarge = false;

  bool get tooLarge => _tooLarge;

  ServiceResult<TorrentSnapshot> read({bool retry = false}) {
    if (retry) _tooLarge = false;
    if (_tooLarge) return Future.value(const Err(_listTooLarge));
    return _reading ??= _sync().whenComplete(() => _reading = null);
  }

  ServiceResult<TorrentSnapshot> _sync() async {
    try {
      var requested = _store.rid;
      for (var attempt = 0; attempt < 2; attempt++) {
        final answer = await _api.maindata(requested);
        switch (answer) {
          case Err(error: MalformedResponse(tooLarge: true)):
            _store.forget();
            _tooLarge = true;
            return const Err(_listTooLarge);
          case Err(:final error):
            _store.forget();
            return Err(error);
          case Ok(:final value):
            switch (_store.accept(value, requested: requested)) {
              case SyncOutcome.applied:
                return Ok(_store.snapshot!);
              case SyncOutcome.malformed:
                return const Err(MalformedResponse());
              case SyncOutcome.restart:
                requested = 0;
            }
        }
      }
      return const Err(MalformedResponse());
    } catch (error) {
      _store.forget();
      _logger.log(
        LogLevel.error,
        'A qBittorrent read failed (${error.runtimeType})',
      );
      return const Err(MalformedResponse());
    }
  }
}

const _listTooLarge = NotReady(listTooLarge);

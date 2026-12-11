library;

import 'package:core/core.dart';

import '../api/qbittorrent_api.dart';
import '../models/torrent_detail.dart';

final class TorrentDetailReader {
  const TorrentDetailReader(this._api, this._logger);

  final QbittorrentApi _api;

  final Logger _logger;

  ServiceResult<TorrentDetails> details(String hash) =>
      _read(hash, _api.properties, TorrentDetails.parse);

  ServiceResult<List<TorrentFile>> files(String hash) =>
      _read(hash, _api.files, TorrentFile.parseAll);

  ServiceResult<List<TorrentTracker>> trackers(String hash) =>
      _read(hash, _api.trackers, TorrentTracker.parseAll);

  ServiceResult<T> _read<T>(
    String hash,
    ServiceResult<String> Function(String hash) read,
    T? Function(String text) parse,
  ) async {
    if (!isTorrentHash(hash)) return const Err(NotFound());
    try {
      final answer = await read(hash);
      final Result<T, ServiceFailure> result = switch (answer) {
        Err(:final error) => Err(error),
        Ok(:final value) => switch (parse(value)) {
          final parsed? => Ok(parsed),
          null => const Err(MalformedResponse()),
        },
      };
      return result;
    } catch (error) {
      _logger.log(
        LogLevel.error,
        'A qBittorrent torrent read failed (${error.runtimeType})',
      );
      return const Err(MalformedResponse());
    }
  }
}

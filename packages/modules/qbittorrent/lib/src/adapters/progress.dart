library;

import 'package:core/core.dart';

import '../models/torrent.dart';
import '../torrents_route.dart' as route;
import 'torrent_feed.dart';

final class QbittorrentProgressAdapter implements TorrentClientOverview {
  QbittorrentProgressAdapter(InstanceContext context, this._feed)
    : _instanceId = context.instance.id;

  final TorrentFeed _feed;

  final String _instanceId;

  @override
  ModuleRoute get torrentsRoute => route.torrentsRoute(_instanceId);

  @override
  ServiceResult<ClientSummary> summary() async => switch (await _feed.read()) {
    Ok(:final value) => Ok(
      value.server.summary(value.counts, value.items.length),
    ),
    Err(:final error) => Err(error),
  };

  @override
  ServiceResult<List<DownloadProgress>> progress() async =>
      switch (await _feed.read()) {
        Ok(:final value) => Ok([
          for (final torrent in value.items) _progress(torrent),
        ]),
        Err(:final error) => Err(error),
      };

  DownloadProgress _progress(Torrent torrent) {
    final v1 = torrent.infohashV1;
    return DownloadProgress(
      instanceId: _instanceId,
      hash: torrent.hash,
      infohashV1: v1 != null && v1.toLowerCase() != torrent.hash.toLowerCase()
          ? v1
          : null,
      progress: torrent.progress,
      downSpeed: torrent.downSpeed,
      eta: torrent.progress < 1 ? torrent.eta : null,
      state: _state(torrent.state),
    );
  }
}

DownloadState _state(TorrentState state) => switch (state) {
  TorrentState.downloading ||
  TorrentState.metadata => DownloadState.downloading,
  TorrentState.stalled => DownloadState.stalled,
  TorrentState.queued => DownloadState.queued,
  TorrentState.paused || TorrentState.stopped => DownloadState.paused,
  TorrentState.completedQueued ||
  TorrentState.completedPaused ||
  TorrentState.completedStopped => DownloadState.completed,
  TorrentState.seeding || TorrentState.seedingIdle => DownloadState.seeding,
  TorrentState.checking => DownloadState.checking,
  TorrentState.allocating || TorrentState.moving => DownloadState.processing,
  TorrentState.error || TorrentState.missingFiles => DownloadState.error,
  TorrentState.unknown => DownloadState.unknown,
};

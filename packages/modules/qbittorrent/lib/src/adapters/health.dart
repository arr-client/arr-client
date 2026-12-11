library;

import 'package:core/core.dart';

import 'torrent_feed.dart';

const _product = 'qBittorrent';

final class QbittorrentHealth implements HealthProvider {
  const QbittorrentHealth(this._feed);

  final TorrentFeed _feed;

  @override
  bool get providesDiskSpace => true;

  @override
  ServiceResult<List<HealthIssue>> health() async =>
      switch (await _feed.read()) {
        Ok(:final value) => Ok(
          healthIssues(value.server.connection, value.server.freeSpace),
        ),
        Err(:final error) => Err(error),
      };

  @override
  ServiceResult<List<DiskSpace>> diskSpace() async =>
      switch (await _feed.read()) {
        Ok(:final value) => Ok([
          if (value.server.freeSpace case final free?)
            DiskSpace(path: _product, free: free, total: 0),
        ]),
        Err(:final error) => Err(error),
      };
}

List<HealthIssue> healthIssues(ClientConnection connection, int? freeSpace) => [
  if (connection == ClientConnection.disconnected)
    const HealthIssue(
      source: _product,
      level: HealthLevel.warning,
      message: 'TorrentClientDisconnectedMessage',
    ),
  if (connection == ClientConnection.firewalled)
    const HealthIssue(
      source: _product,
      level: HealthLevel.warning,
      message: 'TorrentClientFirewalledMessage',
    ),
  if (freeSpace != null && freeSpace < lowDiskSpaceBytes)
    const HealthIssue(
      source: _product,
      level: HealthLevel.warning,
      message: 'TorrentClientDiskSpaceLowMessage',
    ),
];

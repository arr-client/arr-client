import 'package:core/core.dart';

DownloadProtocol recordProtocol(Object? word) => switch (word) {
  'torrent' || 'TorrentDownloadProtocol' => DownloadProtocol.torrent,
  'usenet' || 'UsenetDownloadProtocol' => DownloadProtocol.usenet,
  _ => DownloadProtocol.unknown,
};

/// A qBittorrent 5.3.1 as far as reading its torrents goes. It takes an API
/// key, so that nothing but reads is ever sent to it: what it received is in
/// [FakeServer.requests], and [QbittorrentRequests.writes] says which of those
/// were not reads.
library;

import 'fake_server.dart';

class FakeQbittorrent {
  FakeQbittorrent({required this.apiKey});

  final String apiKey;

  /// The records of `torrents/info`, in the order they were added.
  final torrents = <Map<String, Object?>>[];

  /// Adds a torrent, by [hash]; [more] adds to or replaces its fields.
  Map<String, Object?> torrent(
    String hash, {
    double progress = 0.5,
    String state = 'downloading',
    int speed = 2097152,
    int eta = 720,
    Map<String, Object?> more = const {},
  }) {
    final record = <String, Object?>{
      'hash': hash,
      'name': 'torrent $hash',
      'progress': progress,
      'state': state,
      'dlspeed': speed,
      'eta': eta,
      ...more,
    };
    torrents.add(record);
    return record;
  }

  Reply call(ReceivedRequest request) {
    if (request.headers['authorization'] != 'Bearer $apiKey') {
      return const Reply(403);
    }
    return switch (request.path) {
      '/api/v2/app/version' => const Reply(200, body: 'v5.3.1'),
      '/api/v2/torrents/info' => Reply.json(torrents),
      _ => const Reply(404),
    };
  }
}

extension QbittorrentRequests on FakeServer {
  /// The requests that were not reads, which qBittorrent must never get from
  /// the app: any method but GET.
  List<String> get writes => [
    for (final request in requests)
      if (request.method != 'GET') '${request.method} ${request.path}',
  ];

  /// The paths read, without repeats.
  Set<String> get paths => {for (final request in requests) request.path};

  /// How many times the torrents were read.
  int get torrentReads => requests
      .where((request) => request.path == '/api/v2/torrents/info')
      .length;
}

library;

import 'fake_server.dart';

class FakeQbittorrent {
  FakeQbittorrent({required this.apiKey});

  final String apiKey;

  final torrents = <Map<String, Object?>>[];

  var _reads = 0;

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
      '/api/v2/sync/maindata' => Reply.json({
        'rid': ++_reads,
        'full_update': true,
        'torrents': {
          for (final torrent in torrents)
            torrent['hash']! as String: {
              for (final MapEntry(:key, :value) in torrent.entries)
                if (key != 'hash') key: value,
            },
        },
      }),
      _ => const Reply(404),
    };
  }
}

extension QbittorrentRequests on FakeServer {
  List<String> get writes => [
    for (final request in requests)
      if (request.method != 'GET') '${request.method} ${request.path}',
  ];

  Set<String> get paths => {for (final request in requests) request.path};

  int get torrentReads => requests
      .where((request) => request.path == '/api/v2/sync/maindata')
      .length;
}

library;

import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'torrent_error_text.dart';

const _noEstimate = 8640000;

final _hashShape = RegExp(r'^(?:[0-9a-fA-F]{40}|[0-9a-fA-F]{64})$');

bool isTorrentHash(String text) => _hashShape.hasMatch(text);

enum FilePriority { skipped, normal, high, maximal, mixed, unknown }

enum TrackerStatus { disabled, notContacted, working, updating, notWorking }

enum TrackerKind { dht, pex, lsd, server }

DateTime? _instant(Object? seconds) => seconds is int && seconds > 0
    ? DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true)
    : null;

int _count(Object? value) => value is int && value >= 0 ? value : 0;

int? _known(Object? value) => value is int && value >= 0 ? value : null;

double _ratio(Object? value) {
  if (value is num && value.isFinite) {
    if (value == -1) return -1;
    if (value >= 0) return value.toDouble();
  }
  return 0;
}

double _fraction(Object? value) =>
    value is num && value.isFinite ? value.clamp(0, 1).toDouble() : 0;

Duration? _seconds(Object? value) =>
    value is int && value >= 0 && value < _noEstimate
    ? Duration(seconds: value)
    : null;

Object? _decode(String text) {
  try {
    return jsonDecode(text);
  } on FormatException {
    return null;
  }
}

@immutable
final class TorrentDetails {
  const TorrentDetails({
    required this.totalSize,
    required this.progress,
    required this.pieceSize,
    required this.piecesHave,
    required this.piecesTotal,
    required this.downloaded,
    required this.uploaded,
    required this.wasted,
    required this.ratio,
    required this.activeTime,
    required this.seedingTime,
    required this.addedOn,
    required this.completedOn,
    required this.createdOn,
    required this.lastSeenComplete,
    required this.connections,
    required this.seeds,
    required this.seedsTotal,
    required this.peers,
    required this.peersTotal,
    required this.downSpeed,
    required this.upSpeed,
    required this.downAverage,
    required this.upAverage,
    required this.eta,
    required this.isPrivate,
  });

  final int totalSize;
  final double progress;
  final int pieceSize;
  final int piecesHave;
  final int piecesTotal;
  final int downloaded;
  final int uploaded;
  final int wasted;
  final double ratio;
  final Duration? activeTime;
  final Duration? seedingTime;
  final DateTime? addedOn;
  final DateTime? completedOn;
  final DateTime? createdOn;
  final DateTime? lastSeenComplete;
  final int connections;
  final int seeds;
  final int seedsTotal;
  final int peers;
  final int peersTotal;
  final int downSpeed;
  final int upSpeed;
  final int downAverage;
  final int upAverage;
  final Duration? eta;
  final bool? isPrivate;

  static TorrentDetails? parse(String text) {
    final json = _decode(text);
    if (json is! Map<String, Object?>) return null;
    final total = _count(json['total_size']);
    final have = _count(json['pieces_have']);
    final pieces = _count(json['pieces_num']);
    final privateFlag = json['is_private'] ?? json['private'];
    return TorrentDetails(
      totalSize: total,
      progress: json['progress'] is num
          ? _fraction(json['progress'])
          : (pieces > 0 ? (have / pieces).clamp(0, 1).toDouble() : 0),
      pieceSize: _count(json['piece_size']),
      piecesHave: have,
      piecesTotal: pieces,
      downloaded: _count(json['total_downloaded']),
      uploaded: _count(json['total_uploaded']),
      wasted: _count(json['total_wasted']),
      ratio: _ratio(json['share_ratio']),
      activeTime: _seconds(json['time_elapsed']),
      seedingTime: _seconds(json['seeding_time']),
      addedOn: _instant(json['addition_date']),
      completedOn: _instant(json['completion_date']),
      createdOn: _instant(json['creation_date']),
      lastSeenComplete: _instant(json['last_seen']),
      connections: _count(json['nb_connections']),
      seeds: _count(json['seeds']),
      seedsTotal: _count(json['seeds_total']),
      peers: _count(json['peers']),
      peersTotal: _count(json['peers_total']),
      downSpeed: _count(json['dl_speed']),
      upSpeed: _count(json['up_speed']),
      downAverage: _count(json['dl_speed_avg']),
      upAverage: _count(json['up_speed_avg']),
      eta: _seconds(json['eta']),
      isPrivate: privateFlag is bool ? privateFlag : null,
    );
  }
}

String? relativeFileName(String raw) {
  final unified = raw.replaceAll('\\', '/');
  final absolute =
      unified.startsWith('/') || RegExp(r'^[A-Za-z]:').hasMatch(unified);
  final parts = [
    for (final part in unified.split('/'))
      if (part.isNotEmpty && part != '.' && part != '..') part,
  ];
  if (parts.isEmpty) return null;
  return absolute ? parts.last : parts.join('/');
}

FilePriority priorityOfWire(Object? wire) => switch (wire) {
  0 => FilePriority.skipped,
  1 || 2 || 3 || 4 || 5 => FilePriority.normal,
  6 => FilePriority.high,
  7 => FilePriority.maximal,
  -1 => FilePriority.mixed,
  _ => FilePriority.unknown,
};

@immutable
final class TorrentFile {
  const TorrentFile({
    required this.index,
    required this.name,
    required this.size,
    required this.progress,
    required this.priority,
  });

  final int index;
  final String? name;
  final int size;
  final double progress;
  final FilePriority priority;

  bool get done => progress >= 1;

  static List<TorrentFile>? parseAll(String text) {
    final json = _decode(text);
    if (json is! List<Object?>) return null;
    final files = <TorrentFile>[];
    for (final (position, entry) in json.indexed) {
      if (entry is! Map<String, Object?>) return null;
      final name = entry['name'];
      files.add(
        TorrentFile(
          index: _known(entry['index']) ?? position,
          name: name is String ? relativeFileName(name) : null,
          size: _count(entry['size']),
          progress: _fraction(entry['progress']),
          priority: priorityOfWire(entry['priority']),
        ),
      );
    }
    return List.unmodifiable(files);
  }
}

String? trackerHost(String url) {
  final uri = Uri.tryParse(url.trim());
  if (uri == null ||
      !const {'http', 'https', 'udp', 'ws', 'wss'}.contains(uri.scheme)) {
    return null;
  }
  final host = uri.host;
  if (host.isEmpty ||
      host.contains(':') ||
      RegExp(r'^\d{1,3}(?:\.\d{1,3}){3}$').hasMatch(host)) {
    return null;
  }
  return host.toLowerCase();
}

TrackerKind _kindOf(String url) => switch (url.trim()) {
  '** [DHT] **' => TrackerKind.dht,
  '** [PeX] **' => TrackerKind.pex,
  '** [LSD] **' => TrackerKind.lsd,
  _ => TrackerKind.server,
};

TrackerStatus statusOfTracker(Object? wire) => switch (wire) {
  0 => TrackerStatus.disabled,
  1 => TrackerStatus.notContacted,
  2 => TrackerStatus.working,
  3 => TrackerStatus.updating,
  _ => TrackerStatus.notWorking,
};

@immutable
final class TorrentTracker {
  const TorrentTracker({
    required this.kind,
    required this.host,
    required this.tier,
    required this.status,
    required this.peers,
    required this.seeds,
    required this.leeches,
    required this.downloaded,
    required this.message,
  });

  final TrackerKind kind;
  final String? host;
  final int? tier;
  final TrackerStatus status;
  final int? peers;
  final int? seeds;
  final int? leeches;
  final int? downloaded;
  final String? message;

  static List<TorrentTracker>? parseAll(String text) {
    final json = _decode(text);
    if (json is! List<Object?>) return null;
    final trackers = <TorrentTracker>[];
    for (final entry in json) {
      if (entry is! Map<String, Object?>) return null;
      final url = entry['url'];
      final address = url is String ? url : '';
      final kind = _kindOf(address);
      final message = entry['msg'];
      final tier = entry['tier'];
      trackers.add(
        TorrentTracker(
          kind: kind,
          host: kind == TrackerKind.server ? trackerHost(address) : null,
          tier: tier is int && tier >= 0 ? tier : null,
          status: statusOfTracker(entry['status']),
          peers: _known(entry['num_peers']),
          seeds: _known(entry['num_seeds']),
          leeches: _known(entry['num_leeches']),
          downloaded: _known(entry['num_downloaded']),
          message: message is String ? redactErrorText(message) : null,
        ),
      );
    }
    return List.unmodifiable(trackers);
  }
}

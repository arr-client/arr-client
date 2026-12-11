library;

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

import 'torrent.dart';

@immutable
final class ServerState {
  const ServerState({
    this.downSpeed = 0,
    this.upSpeed = 0,
    this.downLimit,
    this.upLimit,
    this.connection = ClientConnection.unknown,
    this.freeSpace,
    this.allTimeDownloaded,
    this.allTimeUploaded,
    this.ratio,
  });

  factory ServerState.of(Map<String, Object?> fields) => ServerState(
    downSpeed: _count(fields['dl_info_speed']) ?? 0,
    upSpeed: _count(fields['up_info_speed']) ?? 0,
    downLimit: _limit(fields['dl_rate_limit']),
    upLimit: _limit(fields['up_rate_limit']),
    connection: switch (fields['connection_status']) {
      'connected' => ClientConnection.connected,
      'firewalled' => ClientConnection.firewalled,
      'disconnected' => ClientConnection.disconnected,
      _ => ClientConnection.unknown,
    },
    freeSpace: _count(fields['free_space_on_disk']),
    allTimeDownloaded: _count(fields['alltime_dl']),
    allTimeUploaded: _count(fields['alltime_ul']),
    ratio: switch (fields['global_ratio']) {
      final String text => _ratio(double.tryParse(text)),
      final num value => _ratio(value.toDouble()),
      _ => null,
    },
  );

  final int downSpeed;

  final int upSpeed;

  final int? downLimit;

  final int? upLimit;

  final ClientConnection connection;

  final int? freeSpace;

  final int? allTimeDownloaded;

  final int? allTimeUploaded;

  final double? ratio;

  ClientSummary summary(Map<TorrentGroup, int> counts, int total) =>
      ClientSummary(
        downloading: counts[TorrentGroup.downloading] ?? 0,
        completed: counts[TorrentGroup.completed] ?? 0,
        stalled: counts[TorrentGroup.stalled] ?? 0,
        paused: counts[TorrentGroup.paused] ?? 0,
        errored: counts[TorrentGroup.error] ?? 0,
        total: total,
        downSpeed: downSpeed,
        upSpeed: upSpeed,
        downLimit: downLimit,
        upLimit: upLimit,
        connection: connection,
        freeSpace: freeSpace,
        allTimeDownloaded: allTimeDownloaded,
        allTimeUploaded: allTimeUploaded,
        ratio: ratio,
      );
}

int? _count(Object? value) => switch (value) {
  final int number when number >= 0 => number,
  _ => null,
};

int? _limit(Object? value) => switch (value) {
  final int number when number > 0 => number,
  _ => null,
};

double? _ratio(double? value) =>
    value != null && value.isFinite && value >= 0 ? value : null;

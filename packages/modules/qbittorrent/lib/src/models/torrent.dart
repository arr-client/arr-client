library;

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:ui/ui.dart' show foldName;

import 'torrent_error_text.dart';

const _noEstimate = 8640000;

enum TorrentState {
  downloading,
  metadata,
  stalled,
  queued,
  paused,
  stopped,
  completedQueued,
  completedPaused,
  completedStopped,
  seeding,
  seedingIdle,
  checking,
  allocating,
  moving,
  error,
  missingFiles,
  unknown,
}

enum TorrentGroup { downloading, stalled, paused, completed, error, seeding }

TorrentState stateOfWire(Object? wire) => switch (wire) {
  'downloading' || 'forcedDL' => TorrentState.downloading,
  'metaDL' || 'forcedMetaDL' => TorrentState.metadata,
  'stalledDL' => TorrentState.stalled,
  'queuedDL' => TorrentState.queued,
  'pausedDL' => TorrentState.paused,
  'stoppedDL' => TorrentState.stopped,
  'queuedUP' => TorrentState.completedQueued,
  'pausedUP' => TorrentState.completedPaused,
  'stoppedUP' => TorrentState.completedStopped,
  'uploading' || 'forcedUP' => TorrentState.seeding,
  'stalledUP' => TorrentState.seedingIdle,
  'checkingDL' || 'checkingUP' || 'checkingResumeData' => TorrentState.checking,
  'allocating' => TorrentState.allocating,
  'moving' => TorrentState.moving,
  'error' => TorrentState.error,
  'missingFiles' => TorrentState.missingFiles,
  _ => TorrentState.unknown,
};

TorrentGroup? groupOfState(TorrentState state) => switch (state) {
  TorrentState.downloading || TorrentState.metadata => TorrentGroup.downloading,
  TorrentState.stalled => TorrentGroup.stalled,
  TorrentState.paused || TorrentState.stopped => TorrentGroup.paused,
  TorrentState.completedQueued ||
  TorrentState.completedPaused ||
  TorrentState.completedStopped ||
  TorrentState.seeding ||
  TorrentState.seedingIdle => TorrentGroup.completed,
  TorrentState.error || TorrentState.missingFiles => TorrentGroup.error,
  TorrentState.queued ||
  TorrentState.checking ||
  TorrentState.allocating ||
  TorrentState.moving ||
  TorrentState.unknown => null,
};

@immutable
final class Torrent {
  Torrent._({
    required this.hash,
    required this.name,
    required this.size,
    required this.progress,
    required this.downSpeed,
    required this.upSpeed,
    required this.eta,
    required this.wireState,
    required this.state,
    required this.ratio,
    required this.category,
    required this.tags,
    required this.addedOn,
    required this.seeds,
    required this.peers,
    required this.error,
    required this.infohashV1,
  });

  Torrent.empty(this.hash)
    : name = '',
      size = 0,
      progress = 0,
      downSpeed = 0,
      upSpeed = 0,
      eta = null,
      wireState = null,
      state = TorrentState.unknown,
      ratio = 0,
      category = '',
      tags = const [],
      addedOn = null,
      seeds = 0,
      peers = 0,
      error = null,
      infohashV1 = null;

  final String hash;

  final String name;

  final int size;

  final double progress;

  final int downSpeed;

  final int upSpeed;

  final Duration? eta;

  final String? wireState;

  final TorrentState state;

  final double ratio;

  final String category;

  final List<String> tags;

  final DateTime? addedOn;

  final int seeds;

  final int peers;

  final String? error;

  final String? infohashV1;

  late final String folded = foldName(name);

  late final String lowerName = name.toLowerCase();

  List<String> get hashes => [hash, ?infohashV1];

  TorrentGroup? get group => groupOfState(state);

  Duration? get timeLeft => progress >= 1 ? null : eta;

  bool get seeding =>
      switch (state) {
        TorrentState.seeding ||
        TorrentState.seedingIdle ||
        TorrentState.completedQueued => true,
        _ => false,
      } ||
      wireState == 'checkingUP';

  Torrent apply(Map<String, Object?> fields) {
    final wire = fields['state'];
    final nextWire = wire is String ? wire : wireState;
    final done = switch (fields['progress']) {
      final num value => DownloadProgress.progressFrom(value),
      _ => progress,
    };
    final estimate = fields['eta'];
    final added = fields['added_on'];
    final reason = fields['error'];
    return Torrent._(
      hash: hash,
      name: switch (fields['name']) {
        final String value => value,
        _ => name,
      },
      size: switch (fields['size']) {
        final int value when value >= 0 => value,
        _ => size,
      },
      progress: done,
      downSpeed: switch (fields['dlspeed']) {
        final int value => value < 0 ? 0 : value,
        _ => downSpeed,
      },
      upSpeed: switch (fields['upspeed']) {
        final int value => value < 0 ? 0 : value,
        _ => upSpeed,
      },
      eta: estimate is int
          ? (estimate >= 0 && estimate < _noEstimate
                ? Duration(seconds: estimate)
                : null)
          : eta,
      wireState: nextWire,
      state: wire is String ? stateOfWire(wire) : state,
      ratio: switch (fields['ratio']) {
        final num value when value.isFinite && value >= 0 => value.toDouble(),
        final num value when value == -1 => -1,
        _ => ratio,
      },
      category: switch (fields['category']) {
        final String value => value,
        _ => category,
      },
      tags: switch (fields['tags']) {
        final String value => _split(value),
        _ => tags,
      },
      addedOn: added is int
          ? (added > 0
                ? DateTime.fromMillisecondsSinceEpoch(added * 1000, isUtc: true)
                : null)
          : addedOn,
      seeds: switch (fields['num_seeds']) {
        final int value when value >= 0 => value,
        _ => seeds,
      },
      peers: switch (fields['num_leechs']) {
        final int value when value >= 0 => value,
        _ => peers,
      },
      error: reason is String ? redactErrorText(reason) : error,
      infohashV1: switch (fields['infohash_v1']) {
        final String value when value.isNotEmpty => value,
        final String _ => null,
        _ => infohashV1,
      },
    );
  }
}

List<String> _split(String text) => List.unmodifiable([
  for (final part in text.split(','))
    if (part.trim().isNotEmpty) part.trim(),
]);

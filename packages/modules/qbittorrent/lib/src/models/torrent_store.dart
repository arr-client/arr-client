library;

import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'server_state.dart';
import 'torrent.dart';

enum SyncOutcome { applied, restart, malformed }

@immutable
final class TorrentSnapshot {
  const TorrentSnapshot({
    required this.items,
    required this.version,
    required this.fetchedAt,
    required this.counts,
    required this.seedingCount,
    required this.categories,
    required this.tags,
    required this.server,
    this.serverReported = true,
  });

  final List<Torrent> items;

  final int version;

  final DateTime fetchedAt;

  final Map<TorrentGroup, int> counts;

  final int seedingCount;

  final List<String> categories;

  final List<String> tags;

  final ServerState server;

  final bool serverReported;
}

final class TorrentStore {
  final _byHash = <String, Torrent>{};

  final _server = <String, Object?>{};

  var _rid = 0;

  var _version = 0;

  TorrentSnapshot? _snapshot;

  int get rid => _rid;

  int get length => _byHash.length;

  TorrentSnapshot? get snapshot => _snapshot;

  void forget() => _rid = 0;

  SyncOutcome accept(String text, {required int requested, DateTime? at}) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      _rid = 0;
      return SyncOutcome.malformed;
    }
    final outcome = _apply(json, requested);
    if (outcome != SyncOutcome.applied) {
      _rid = 0;
      return outcome;
    }
    _snapshot = _summarise(at ?? DateTime.now());
    return outcome;
  }

  SyncOutcome _apply(Object? json, int requested) {
    if (json is! Map<String, Object?>) return SyncOutcome.malformed;
    final rid = json['rid'];
    final changed = json['torrents'] ?? const <String, Object?>{};
    final removed = json['torrents_removed'] ?? const <Object?>[];
    final full = json['full_update'] == true;
    if (rid is! int ||
        rid < 0 ||
        changed is! Map<String, Object?> ||
        removed is! List<Object?> ||
        (json['full_update'] != null && json['full_update'] is! bool)) {
      return SyncOutcome.malformed;
    }
    for (final entry in changed.entries) {
      if (entry.key.isEmpty || entry.value is! Map<String, Object?>) {
        return SyncOutcome.malformed;
      }
    }
    for (final hash in removed) {
      if (hash is! String) return SyncOutcome.malformed;
    }
    if (!full && requested != 0 && rid <= requested) {
      return SyncOutcome.restart;
    }
    if (full || requested == 0) {
      _byHash.clear();
      _server.clear();
    }
    if (json['server_state'] case final Map<String, Object?> state) {
      _server.addAll(state);
    }
    for (final hash in removed) {
      _byHash.remove(hash);
    }
    for (final entry in changed.entries) {
      final known = _byHash[entry.key] ?? Torrent.empty(entry.key);
      _byHash[entry.key] = known.apply(entry.value! as Map<String, Object?>);
    }
    _rid = rid;
    _version++;
    return SyncOutcome.applied;
  }

  TorrentSnapshot _summarise(DateTime at) {
    final counts = {
      for (final group in TorrentGroup.values)
        if (group != TorrentGroup.seeding) group: 0,
    };
    var seedingCount = 0;
    final categories = <String>{};
    final tags = <String>{};
    for (final torrent in _byHash.values) {
      if (torrent.seeding) seedingCount++;
      if (torrent.group case final group?) counts[group] = counts[group]! + 1;
      if (torrent.category.isNotEmpty) categories.add(torrent.category);
      tags.addAll(torrent.tags);
    }
    return TorrentSnapshot(
      items: List.unmodifiable(_byHash.values),
      version: _version,
      fetchedAt: at,
      counts: counts,
      seedingCount: seedingCount,
      categories: (categories.toList()..sort()),
      tags: (tags.toList()..sort()),
      server: ServerState.of(_server),
      serverReported: _server.isNotEmpty,
    );
  }
}

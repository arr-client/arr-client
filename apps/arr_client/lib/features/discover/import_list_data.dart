library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../calendar/today.dart';
import 'discover_rails_data.dart' show discoverRailStale;

const importListRailLimit = 40;

enum ImportListEmptyReason { noLists, notFilled, unknown }

final class ImportListRail {
  const ImportListRail({
    this.shelf,
    this.readAt,
    this.reading = false,
    this.failure,
    this.listCount,
  });

  final ImportListMovieShelf? shelf;

  final DateTime? readAt;

  final bool reading;

  final ServiceFailure? failure;

  final int? listCount;

  bool get unread => shelf == null;

  List<AddCandidate> get shown =>
      (shelf?.movies ?? const []).take(importListRailLimit).toList();

  ImportListEmptyReason get emptyReason => switch (listCount) {
    0 => ImportListEmptyReason.noLists,
    final count? when count > 0 => ImportListEmptyReason.notFilled,
    _ => ImportListEmptyReason.unknown,
  };

  ImportListRail loading() => ImportListRail(
    shelf: shelf,
    readAt: readAt,
    reading: true,
    listCount: listCount,
  );

  ImportListRail failed(ServiceFailure failure) => ImportListRail(
    shelf: shelf,
    readAt: readAt,
    failure: failure,
    listCount: listCount,
  );

  DateTime? staleSince(DateTime now) {
    final at = readAt;
    if (shelf == null || at == null) return null;
    if (failure != null || now.difference(at) > discoverRailStale) return at;
    return null;
  }
}

final importListRailProvider =
    NotifierProvider.family<ImportListRailNotifier, ImportListRail, String>(
      ImportListRailNotifier.new,
    );

class ImportListRailNotifier extends Notifier<ImportListRail> {
  ImportListRailNotifier(this.instanceId);

  final String instanceId;

  var _round = 0;

  @override
  ImportListRail build() {
    Future.microtask(reload);
    return const ImportListRail(reading: true);
  }

  Future<void> reload() async {
    if (!ref.mounted) return;
    final round = ++_round;
    state = state.loading();
    final lookup = ref
        .read(scopeProvider)
        ?.instance(instanceId)
        ?.capability(CapabilityKind.lookup);
    if (lookup is! ImportListMovies) {
      state = state.failed(const NotFound());
      return;
    }
    Result<ImportListMovieShelf, ServiceFailure> answer;
    try {
      answer = await lookup.importListMovies();
    } on Object {
      answer = const Err(MalformedResponse());
    }
    int? listCount;
    if (answer case Ok(:final value) when value.movies.isEmpty) {
      listCount = await _countLists(lookup);
    }
    if (!ref.mounted || round != _round) return;
    state = switch (answer) {
      Ok(:final value) => ImportListRail(
        shelf: value,
        readAt: ref.read(clockProvider)(),
        listCount: listCount,
      ),
      Err(:final error) => state.failed(error),
    };
  }

  Future<int?> _countLists(LookupProvider lookup) async {
    if (lookup is! ImportLists) return null;
    try {
      return switch (await lookup.importLists()) {
        Ok(:final value) => value.length,
        Err() => null,
      };
    } on Object {
      return null;
    }
  }
}

bool offersImportListMovies(ProfileScope? scope, String instanceId) =>
    scope?.instance(instanceId)?.capability(CapabilityKind.lookup)
        is ImportListMovies;

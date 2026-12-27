library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../calendar/today.dart';
import 'discover_rails_data.dart';

final class CollectionShelf {
  const CollectionShelf({
    this.gaps,
    this.readAt,
    this.reading = false,
    this.failure,
  });

  final List<CollectionGap>? gaps;

  final DateTime? readAt;

  final bool reading;

  final ServiceFailure? failure;

  CollectionShelf loading() =>
      CollectionShelf(gaps: gaps, readAt: readAt, reading: true);

  CollectionShelf failed(ServiceFailure failure) =>
      CollectionShelf(gaps: gaps, readAt: readAt, failure: failure);

  DateTime? staleSince(DateTime now) {
    final at = readAt;
    if (gaps == null || at == null) return null;
    if (failure != null || now.difference(at) > discoverRailStale) return at;
    return null;
  }
}

bool offersCollectionShelf(ProfileScope? scope, String libraryId) =>
    scope?.instance(libraryId)?.capability(CapabilityKind.library)
        is MovieCollectionGaps;

final collectionShelfProvider =
    NotifierProvider.family<CollectionShelfNotifier, CollectionShelf, String>(
      CollectionShelfNotifier.new,
    );

class CollectionShelfNotifier extends Notifier<CollectionShelf> {
  CollectionShelfNotifier(this.libraryId);

  final String libraryId;

  var _round = 0;

  @override
  CollectionShelf build() {
    ref.listen(discoverReloadProvider, (_, _) => unawaited(reload()));
    Future.microtask(reload);
    return const CollectionShelf(reading: true);
  }

  Future<void> reload() async {
    if (!ref.mounted) return;
    final round = ++_round;
    state = state.loading();
    final library = ref
        .read(scopeProvider)
        ?.instance(libraryId)
        ?.capability(CapabilityKind.library);
    if (library is! MovieCollectionGaps) {
      state = state.failed(const NotFound());
      return;
    }
    Result<List<CollectionGap>, ServiceFailure> answer;
    try {
      answer = await library.unfinishedCollections();
    } on Object {
      answer = const Err(MalformedResponse());
    }
    if (!ref.mounted || round != _round) return;
    state = switch (answer) {
      Ok(:final value) => CollectionShelf(
        gaps: value,
        readAt: ref.read(clockProvider)(),
      ),
      Err(:final error) => state.failed(error),
    };
  }
}

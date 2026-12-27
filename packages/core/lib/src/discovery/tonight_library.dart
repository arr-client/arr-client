import 'dart:math';

import '../models/item_state.dart';
import '../models/library_item.dart';
import '../models/media_kind.dart';
import 'tonight_pick.dart';

typedef LibraryCandidate = ({String instanceId, LibraryItem item});

bool _held(LibraryItem item) =>
    item.state == ItemState.downloaded || item.state == ItemState.partial;

bool _admitted(TonightKind kind, MediaKind media) => switch (kind) {
  TonightKind.all => media == MediaKind.movie || media == MediaKind.series,
  TonightKind.movies => media == MediaKind.movie,
  TonightKind.series => media == MediaKind.series,
  TonightKind.music || TonightKind.books => false,
};

List<LibraryCandidate> tonightLibrary(
  List<LibraryCandidate> saved, {
  required int seed,
  TonightKind kind = TonightKind.all,
}) {
  final ordered =
      [
        for (final candidate in saved)
          if (_held(candidate.item) && _admitted(kind, candidate.item.ref.kind))
            candidate,
      ]..sort((a, b) {
        final byService = a.instanceId.compareTo(b.instanceId);
        return byService != 0
            ? byService
            : a.item.ref.remoteId.compareTo(b.item.ref.remoteId);
      });
  return ordered..shuffle(Random(seed));
}

int? libraryAddedDaysAgo(LibraryItem item, DateTime now) {
  final added = item.addedAt;
  if (added == null) return null;
  final days = _day(now) - _day(added);
  return days < 0 ? null : days;
}

int _day(DateTime instant) {
  final local = instant.toLocal();
  return DateTime.utc(
        local.year,
        local.month,
        local.day,
      ).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
}

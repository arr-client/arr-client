library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../calendar/today.dart';
import '../library/library_details.dart';

const heldMaxAge = Duration(days: 1);

sealed class HeldState {
  const HeldState();
}

final class HeldLoading extends HeldState {
  const HeldLoading();
}

final class HeldUnread extends HeldState {
  const HeldUnread();
}

final class HeldRead extends HeldState {
  const HeldRead({required this.state, this.files, this.episodes});

  final ItemState state;

  final int? files;

  final int? episodes;

  @override
  bool operator ==(Object other) =>
      other is HeldRead &&
      other.state == state &&
      other.files == files &&
      other.episodes == episodes;

  @override
  int get hashCode => Object.hash(state, files, episodes);
}

final class HeldLine {
  const HeldLine({required this.name, required this.held});

  final String name;

  final HeldState held;
}

final heldStateProvider = FutureProvider.autoDispose.family<HeldRead?, ItemRef>(
  (ref, item) async {
    final scope = ref.watch(scopeProvider);
    final now = ref.read(clockProvider)();
    final library = scope
        ?.providers(CapabilityKind.library)
        .where((entry) => entry.$1.instance.id == item.instanceId)
        .map((entry) => entry.$2)
        .where((provider) => provider.itemKind == item.kind)
        .firstOrNull;
    if (library == null) return null;
    final Result<Cached<LibraryItem>?, ServiceFailure> result;
    try {
      result = await library.cachedItem(item);
    } catch (_) {
      return null;
    }
    if (result case Ok(value: final cached?)
        when now.difference(cached.fetchedAt) < heldMaxAge) {
      final found = cached.value;
      return switch (found) {
        Series(:final episodeFileCount, :final episodeCount)
            when episodeCount > 0 =>
          HeldRead(
            state: tileState(found, null),
            files: episodeFileCount,
            episodes: episodeCount,
          ),
        _ => HeldRead(state: tileState(found, null)),
      };
    }
    return null;
  },
);

HeldState heldOf(AsyncValue<HeldRead?> value) => switch (value) {
  AsyncData(value: final read?) => read,
  AsyncData() || AsyncError() => const HeldUnread(),
  _ => const HeldLoading(),
};

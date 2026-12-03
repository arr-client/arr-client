import 'package:core/core.dart';

/// What a series' or an episode's queue entries do to its state.
///
/// An entry that is being transferred (or imported) makes the item downloading.
/// A finished one that is blocked or has failed needs attention: nothing is
/// downloading, but the item is not settled by its files either, and the
/// Activity tab says why. One that waits for the next import cycle
/// (importPending, which every completed download passes through), is imported
/// or is ignored has no effect. The effects are in the order they win.
enum QueueEffect {
  /// The queue says nothing of the item.
  none,

  /// A finished download is blocked or has failed.
  needsAttention,

  /// Something is being transferred.
  downloading;

  /// The effect of one entry.
  static QueueEffect of(QueueItem item) => switch (item.trackedState) {
    TrackedState.importBlocked ||
    TrackedState.failedPending ||
    TrackedState.failed => needsAttention,
    // importPending is where every completed download waits for Sonarr's next
    // import cycle, so it says nothing: the files decide.
    TrackedState.importPending ||
    TrackedState.imported ||
    TrackedState.ignored => none,
    TrackedState.downloading ||
    TrackedState.importing ||
    TrackedState.unknown => downloading,
  };

  /// The strongest effect of [items].
  static QueueEffect ofAll(Iterable<QueueItem> items) =>
      items.fold(none, (strongest, item) {
        final effect = of(item);
        return effect.index > strongest.index ? effect : strongest;
      });

  /// The effect on each id that [key] names, over [queue].
  static Map<int, QueueEffect> byId(
    List<QueueItem> queue,
    int? Function(QueueItem item) key,
  ) {
    final effects = <int, QueueEffect>{};
    for (final item in queue) {
      final id = key(item);
      if (id == null) continue;
      final effect = of(item);
      if (effect.index > (effects[id]?.index ?? 0)) effects[id] = effect;
    }
    return effects;
  }
}

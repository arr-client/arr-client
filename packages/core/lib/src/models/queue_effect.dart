import 'queue_item.dart';
import 'queue_severity.dart';
import 'tracked_state.dart';

/// What a series' or an episode's queue entries do to its state.
///
/// An entry that is being transferred (or imported) makes the item downloading.
/// A finished one that is blocked, has failed, or waits to be imported with a
/// warning or an error needs attention: nothing is downloading, but the item is
/// not settled by its files either, and the Activity tab says why. One that
/// waits to be imported without a warning (importPending, which every completed
/// download passes through), is imported or is ignored has no effect.
/// The effects are in the order they win.
enum QueueEffect {
  /// The queue says nothing of the item.
  none,

  /// A finished download is blocked, has failed, or is stuck with a warning.
  needsAttention,

  /// Something is being transferred.
  downloading;

  /// The effect of one entry.
  ///
  /// importPending is where every completed download waits for Sonarr's next
  /// import cycle, so on its own it says nothing: the files decide. But Sonarr
  /// also leaves an entry there, with a warning, when it finds nothing to
  /// import or cannot use the output path (a remote path mapping): that one
  /// waits for the user.
  static QueueEffect of(QueueItem item) => switch (item.trackedState) {
    TrackedState.importBlocked ||
    TrackedState.failedPending ||
    TrackedState.failed => needsAttention,
    TrackedState.importPending when _warned(item.severity) => needsAttention,
    TrackedState.importPending ||
    TrackedState.imported ||
    TrackedState.ignored => none,
    TrackedState.downloading ||
    TrackedState.importing ||
    TrackedState.unknown => downloading,
  };

  static bool _warned(QueueSeverity severity) =>
      severity == QueueSeverity.warning || severity == QueueSeverity.error;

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

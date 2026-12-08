library;

import 'package:core/core.dart';

typedef QueueEffects = Map<ItemRef, QueueEffect>;

QueueEffects bookEffects(List<QueueItem> queue) =>
    _effects(queue, (item) => item.itemRef);

QueueEffects authorEffects(List<QueueItem> queue) =>
    _effects(queue, (item) => item.parent);

QueueEffects _effects(
  List<QueueItem> queue,
  ItemRef? Function(QueueItem item) key,
) {
  final grouped = <ItemRef, List<QueueItem>>{};
  for (final item in queue) {
    if (key(item) case final ref?) (grouped[ref] ??= []).add(item);
  }
  return {
    for (final MapEntry(:key, :value) in grouped.entries)
      key: QueueEffect.ofAll(value),
  };
}

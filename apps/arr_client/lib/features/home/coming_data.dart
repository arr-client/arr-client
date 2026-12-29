library;

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../activity/queue/queue_controller.dart';
import '../activity/queue/waiting_release.dart';
import 'rails_data.dart';

@immutable
final class ComingTitle {
  const ComingTitle({
    required this.instanceId,
    required this.target,
    required this.title,
    required this.images,
    required this.item,
  });

  final String instanceId;

  final ItemRef target;

  final String title;

  final List<MediaImage> images;

  final QueueItem item;

  bool get waiting => isWaitingRelease(item);

  double get ring => ringValue(item.progress);

  @override
  bool operator ==(Object other) =>
      other is ComingTitle &&
      other.target == target &&
      other.title == title &&
      other.item.id == item.id &&
      other.item.eta == item.eta &&
      other.item.progress == item.progress &&
      other.waiting == waiting &&
      listEquals(other._pictures, _pictures);

  List<(MediaImageType, String?, Uri?)> get _pictures => [
    for (final image in images)
      (image.type, image.instancePath, image.remoteUrl),
  ];

  @override
  int get hashCode => Object.hash(
    target,
    title,
    item.id,
    item.eta,
    item.progress,
    waiting,
    Object.hashAll(_pictures),
  );
}

double ringValue(double progress) =>
    progress.isNaN ? 0 : progress.clamp(0.0, 1.0);

bool isComing(QueueItem item) =>
    item.itemRef != null &&
    item.progress < 1 &&
    item.trackedState == TrackedState.downloading &&
    QueueEffect.of(item) == QueueEffect.downloading &&
    (item.status == QueueStatus.downloading || isWaitingRelease(item));

ComingTitle? _titleOf(String instanceId, QueueItem item) {
  final ref = item.itemRef;
  if (ref == null) return null;
  final (target, name, images) = switch (ref.kind) {
    MediaKind.movie => (ref, item.movie?.label, item.movie?.images),
    MediaKind.episode => (
      item.parent?.kind == MediaKind.series ? item.parent : null,
      item.details?.seriesTitle,
      item.episode?.images,
    ),
    _ => (null, null, null),
  };
  if (target == null || name == null || name.isEmpty) return null;
  return ComingTitle(
    instanceId: instanceId,
    target: target,
    title: name,
    images: images ?? const [],
    item: item,
  );
}

int _soonest(ComingTitle a, ComingTitle b) {
  if (a.waiting != b.waiting) return a.waiting ? 1 : -1;
  final first = a.item.eta;
  final second = b.item.eta;
  if (first == null && second == null) return 0;
  if (first == null) return 1;
  if (second == null) return -1;
  return first.compareTo(second);
}

List<ComingTitle> comingTitles(
  QueueState state, {
  bool Function(QueueItem item)? keep,
}) {
  final found = <ComingTitle>[];
  for (final queue in state.queues) {
    final items = queue.items;
    if (items == null || queue.isStale) continue;
    for (final item in items) {
      if (!isComing(item)) continue;
      if (keep != null && !keep(item)) continue;
      final title = _titleOf(queue.instance.instance.id, item);
      if (title != null) found.add(title);
    }
  }
  final ordered = found.indexed.toList()
    ..sort((a, b) {
      final byTime = _soonest(a.$2, b.$2);
      return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
    });
  final seen = <(String, ItemRef)>{};
  final shown = <ComingTitle>[];
  for (final (_, title) in ordered) {
    if (!seen.add((title.instanceId, title.target))) continue;
    shown.add(title);
    if (shown.length == feedRailLimit) break;
  }
  return shown;
}

@immutable
final class ComingList {
  const ComingList(this.titles);

  final List<ComingTitle> titles;

  @override
  bool operator ==(Object other) =>
      other is ComingList && listEquals(other.titles, titles);

  @override
  int get hashCode => Object.hashAll(titles);
}

final comingProvider = Provider<ComingList>(
  (ref) => ComingList(comingTitles(ref.watch(queueProvider))),
);

bool arrivesAtClient(QueueItem item, String own, Set<String> others) {
  if (item.protocol == DownloadProtocol.usenet) return false;
  final client = item.downloadClient?.toLowerCase();
  if (client == null) return true;
  return client == own || !others.contains(client);
}

final clientComingProvider = Provider.autoDispose.family<ComingList, String>((
  ref,
  instanceId,
) {
  final scope = ref.watch(scopeProvider);
  final own = scope?.instance(instanceId)?.instance.name.toLowerCase();
  final others = {
    for (final (active, provider)
        in scope?.providers(CapabilityKind.downloadProgress) ??
            const <(ActiveInstance, DownloadProgressProvider)>[])
      if (provider is TorrentClientOverview && active.instance.id != instanceId)
        active.instance.name.toLowerCase(),
  };
  return ComingList(
    comingTitles(
      ref.watch(queueProvider),
      keep: (item) => arrivesAtClient(item, own ?? '', others),
    ),
  );
});

library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import 'queue_controller.dart';
import 'seen_alerts_controller.dart';

final queueViewProvider = NotifierProvider<QueueViewController, QueueView>(
  QueueViewController.new,
);

final queueAlertsProvider = Provider<QueueAlerts>((ref) {
  final queues = ref.watch(queueProvider).queues;
  final seen = ref.watch(seenAlertsProvider);
  return QueueAlerts.ofQueues({
    for (final queue in queues)
      if (!queue.isStale) queue.instance.instance.id: queue.items ?? const [],
  }, seen: seen);
});

QueueControls? queueControls(ActiveInstance instance) =>
    switch (instance.capability(CapabilityKind.queue)) {
      final QueueControls controls => controls,
      _ => null,
    };

class QueueViewController extends Notifier<QueueView> {
  String? _profile;
  var _picked = false;

  @override
  QueueView build() {
    final profile = ref.watch(
      scopeProvider.select((scope) => scope?.profileId),
    );
    _profile = profile;
    _picked = false;
    if (profile != null) unawaited(_load(profile));
    return const QueueView();
  }

  Future<void> _load(String profile) async {
    final services = ref.read(appServicesProvider);
    try {
      final saved = await services.preferences.queueSort(profile);
      if (!ref.mounted || _profile != profile || _picked) return;
      state = state.copyWith(sort: saved.sort, ascending: saved.ascending);
    } catch (error) {
      services.log.log(
        LogLevel.warning,
        'The queue order was not read (${error.runtimeType})',
      );
    }
  }

  Future<void> sortBy(QueueSort sort, {required bool ascending}) async {
    _picked = true;
    state = state.copyWith(sort: sort, ascending: ascending);
    final profile = _profile;
    if (profile == null) return;
    final services = ref.read(appServicesProvider);
    try {
      await services.preferences.saveQueueSort(
        profile,
        sort,
        ascending: ascending,
      );
    } catch (error) {
      services.log.log(
        LogLevel.warning,
        'The queue order was not saved (${error.runtimeType})',
      );
    }
  }

  void filter(QueueFilter filter) => state = state.copyWith(filter: filter);
}

const queueOrders = <(QueueSort, bool)>[
  (QueueSort.added, false),
  (QueueSort.added, true),
  (QueueSort.progress, false),
  (QueueSort.progress, true),
  (QueueSort.timeLeft, true),
  (QueueSort.timeLeft, false),
  (QueueSort.title, true),
  (QueueSort.title, false),
  (QueueSort.size, false),
  (QueueSort.size, true),
  (QueueSort.series, true),
  (QueueSort.series, false),
];

String queueOrderName(
  AppLocalizations strings,
  QueueSort sort,
  bool ascending,
) => switch ((sort, ascending)) {
  (QueueSort.added, false) => strings.queueSortAddedDesc,
  (QueueSort.added, true) => strings.queueSortAddedAsc,
  (QueueSort.progress, false) => strings.queueSortProgressDesc,
  (QueueSort.progress, true) => strings.queueSortProgressAsc,
  (QueueSort.timeLeft, true) => strings.queueSortTimeLeftAsc,
  (QueueSort.timeLeft, false) => strings.queueSortTimeLeftDesc,
  (QueueSort.title, true) => strings.queueSortTitleAsc,
  (QueueSort.title, false) => strings.queueSortTitleDesc,
  (QueueSort.size, false) => strings.queueSortSizeDesc,
  (QueueSort.size, true) => strings.queueSortSizeAsc,
  (QueueSort.series, true) => strings.queueSortSeriesAsc,
  (QueueSort.series, false) => strings.queueSortSeriesDesc,
};

String queueStatusFilterName(
  AppLocalizations strings,
  QueueStatusFilter status,
) => switch (status) {
  QueueStatusFilter.downloading => strings.queueDownloading,
  QueueStatusFilter.paused => strings.queuePaused,
  QueueStatusFilter.queued => strings.queueQueued,
  QueueStatusFilter.importPending => strings.queueImportPending,
  QueueStatusFilter.failed => strings.queueFailed,
  QueueStatusFilter.warning => strings.queueSeverityWarning,
};

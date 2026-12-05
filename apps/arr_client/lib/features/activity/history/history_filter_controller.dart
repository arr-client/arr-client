library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';

final historyFilterProvider =
    NotifierProvider<HistoryFilterController, HistoryFilter>(
      HistoryFilterController.new,
    );

final blocklistFilterProvider =
    NotifierProvider<BlocklistFilterController, BlocklistFilter>(
      BlocklistFilterController.new,
    );

final class HistoryFilterController extends Notifier<HistoryFilter> {
  @override
  HistoryFilter build() {
    ref.watch(scopeProvider.select((scope) => scope?.profileId));
    return const HistoryFilter();
  }

  void set(HistoryFilter filter) => state = filter;
}

final class BlocklistFilterController extends Notifier<BlocklistFilter> {
  @override
  BlocklistFilter build() {
    ref.watch(scopeProvider.select((scope) => scope?.profileId));
    return const BlocklistFilter();
  }

  void set(BlocklistFilter filter) => state = filter;
}

final historyChoicesProvider =
    FutureProvider.autoDispose<Result<HistoryChoices, ServiceFailure>>((
      ref,
    ) async {
      final scope = ref.watch(scopeProvider);
      final providers = [
        for (final (_, provider)
            in scope?.providers(CapabilityKind.history) ?? const [])
          if (provider is HistoryControls) provider,
      ];
      final series = <ItemRef, SeriesChoice>{};
      final qualities = <int, HistoryChoice>{};
      final languages = <int, HistoryChoice>{};
      ServiceFailure? failure;
      var any = false;
      for (final provider in providers) {
        switch (await provider.choices()) {
          case Ok(:final value):
            any = true;
            for (final choice in value.series) {
              series.putIfAbsent(choice.ref, () => choice);
            }
            for (final choice in value.qualities) {
              qualities.putIfAbsent(choice.id, () => choice);
            }
            for (final choice in value.languages) {
              languages.putIfAbsent(choice.id, () => choice);
            }
          case Err(:final error):
            failure ??= error;
        }
      }
      if (!any && failure != null) return Err(failure);
      return Ok(
        HistoryChoices(
          series: series.values.toList(),
          qualities: qualities.values.toList(),
          languages: languages.values.toList(),
        ),
      );
    });

library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';

final wantedQueryProvider =
    AsyncNotifierProvider.autoDispose<WantedQueryController, WantedQuery>(
      WantedQueryController.new,
    );

class WantedQueryController extends AsyncNotifier<WantedQuery> {
  @override
  Future<WantedQuery> build() async {
    final profile = ref.watch(
      scopeProvider.select((scope) => scope?.profileId),
    );
    if (profile == null) return const WantedQuery();
    final preferences = ref.read(appServicesProvider).preferences;
    try {
      return await preferences.wantedQuery(profile);
    } catch (error) {
      ref
          .read(appServicesProvider)
          .log
          .log(
            LogLevel.warning,
            'The wanted view was not read (${error.runtimeType})',
          );
      return const WantedQuery();
    }
  }

  Future<void> change(WantedQuery query) async {
    final profile = ref.read(scopeProvider)?.profileId;
    state = AsyncData(query);
    if (profile == null) return;
    final services = ref.read(appServicesProvider);
    try {
      await services.preferences.saveWantedQuery(profile, query);
    } catch (error) {
      services.log.log(
        LogLevel.warning,
        'The wanted view was not saved (${error.runtimeType})',
      );
    }
  }
}

const wantedOrders = <(WantedSort, bool)>[
  (WantedSort.series, true),
  (WantedSort.series, false),
  (WantedSort.airDate, false),
  (WantedSort.airDate, true),
  (WantedSort.lastSearch, true),
  (WantedSort.lastSearch, false),
];

String wantedOrderName(
  AppLocalizations strings,
  WantedSort sort,
  bool ascending,
) => switch ((sort, ascending)) {
  (WantedSort.series, true) => strings.wantedSortSeriesAsc,
  (WantedSort.series, false) => strings.wantedSortSeriesDesc,
  (WantedSort.airDate, false) => strings.wantedSortAirDateDesc,
  (WantedSort.airDate, true) => strings.wantedSortAirDateAsc,
  (WantedSort.lastSearch, true) => strings.wantedSortLastSearchAsc,
  (WantedSort.lastSearch, false) => strings.wantedSortLastSearchDesc,
};

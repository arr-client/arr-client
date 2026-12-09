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
  (WantedSort.title, true),
  (WantedSort.title, false),
  (WantedSort.airDate, false),
  (WantedSort.airDate, true),
  (WantedSort.releaseDate, false),
  (WantedSort.releaseDate, true),
  (WantedSort.artist, true),
  (WantedSort.artist, false),
  (WantedSort.inCinemas, false),
  (WantedSort.inCinemas, true),
  (WantedSort.digitalRelease, false),
  (WantedSort.digitalRelease, true),
  (WantedSort.physicalRelease, false),
  (WantedSort.physicalRelease, true),
  (WantedSort.added, false),
  (WantedSort.added, true),
  (WantedSort.lastSearch, true),
  (WantedSort.lastSearch, false),
];

List<(WantedSort, bool)> offeredOrders(Set<WantedSort> offered) => [
  for (final order in wantedOrders)
    if (offered.contains(order.$1)) order,
];

WantedQuery? wantedDefaultOrder(WantedProvider provider) =>
    provider is WantedDefaultOrder ? provider.defaultOrder : null;

WantedQuery resolveWantedQuery(
  WantedQuery query,
  Set<WantedSort> offered, {
  WantedQuery? fallback,
}) {
  if (offered.isEmpty || offered.contains(query.sort)) return query;
  final (sort, ascending) = fallback != null && offered.contains(fallback.sort)
      ? (fallback.sort, fallback.ascending)
      : offeredOrders(offered).first;
  return query.copyWith(sort: sort, ascending: ascending);
}

String wantedOrderName(
  AppLocalizations strings,
  WantedSort sort,
  bool ascending, {
  bool series = false,
  Set<MediaKind> creatorsOf = const {},
}) => switch ((sort, ascending)) {
  (WantedSort.title, true) =>
    series ? strings.wantedSortSeriesAsc : strings.wantedSortTitleAsc,
  (WantedSort.title, false) =>
    series ? strings.wantedSortSeriesDesc : strings.wantedSortTitleDesc,
  (WantedSort.airDate, false) => strings.wantedSortAirDateDesc,
  (WantedSort.airDate, true) => strings.wantedSortAirDateAsc,
  (WantedSort.releaseDate, false) => strings.wantedSortReleaseDateDesc,
  (WantedSort.releaseDate, true) => strings.wantedSortReleaseDateAsc,
  (WantedSort.artist, true) =>
    !creatorsOf.contains(MediaKind.book)
        ? strings.wantedSortArtistAsc
        : creatorsOf.contains(MediaKind.album)
        ? strings.wantedSortCreatorAsc
        : strings.wantedSortAuthorAsc,
  (WantedSort.artist, false) =>
    !creatorsOf.contains(MediaKind.book)
        ? strings.wantedSortArtistDesc
        : creatorsOf.contains(MediaKind.album)
        ? strings.wantedSortCreatorDesc
        : strings.wantedSortAuthorDesc,
  (WantedSort.inCinemas, false) => strings.wantedSortInCinemasDesc,
  (WantedSort.inCinemas, true) => strings.wantedSortInCinemasAsc,
  (WantedSort.digitalRelease, false) => strings.wantedSortDigitalDesc,
  (WantedSort.digitalRelease, true) => strings.wantedSortDigitalAsc,
  (WantedSort.physicalRelease, false) => strings.wantedSortPhysicalDesc,
  (WantedSort.physicalRelease, true) => strings.wantedSortPhysicalAsc,
  (WantedSort.added, false) => strings.wantedSortAddedDesc,
  (WantedSort.added, true) => strings.wantedSortAddedAsc,
  (WantedSort.lastSearch, true) => strings.wantedSortLastSearchAsc,
  (WantedSort.lastSearch, false) => strings.wantedSortLastSearchDesc,
};

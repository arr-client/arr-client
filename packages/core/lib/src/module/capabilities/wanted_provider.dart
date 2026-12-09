import '../../models/item_ref.dart';
import '../../models/library_item.dart';
import '../../models/media_kind.dart';
import '../../models/result_page.dart';
import '../capability.dart';
import '../service_result.dart';

abstract interface class WantedProvider implements Capability {
  ServiceResult<ResultPage<LibraryItem>> missing({int page = 1});

  ServiceResult<ResultPage<LibraryItem>> cutoffUnmet({int page = 1});
}

enum WantedSort {
  title,
  airDate,
  releaseDate,
  artist,
  inCinemas,
  digitalRelease,
  physicalRelease,
  added,
  lastSearch,
}

final class WantedQuery {
  const WantedQuery({
    this.sort = WantedSort.airDate,
    this.ascending = false,
    this.monitored = true,
  });

  final WantedSort sort;

  final bool ascending;

  final bool monitored;

  WantedQuery copyWith({WantedSort? sort, bool? ascending, bool? monitored}) =>
      WantedQuery(
        sort: sort ?? this.sort,
        ascending: ascending ?? this.ascending,
        monitored: monitored ?? this.monitored,
      );

  @override
  bool operator ==(Object other) =>
      other is WantedQuery &&
      other.sort == sort &&
      other.ascending == ascending &&
      other.monitored == monitored;

  @override
  int get hashCode => Object.hash(sort, ascending, monitored);
}

abstract interface class WantedControls implements WantedProvider {
  List<WantedSort> get sorts;

  Set<MediaKind> get monitorable;

  ServiceResult<ResultPage<LibraryItem>> missingBy(
    WantedQuery query, {
    int page = 1,
  });

  ServiceResult<ResultPage<LibraryItem>> cutoffUnmetBy(
    WantedQuery query, {
    int page = 1,
  });

  ServiceResult<void> setMonitored(List<ItemRef> items, bool monitored);
}

abstract interface class WantedDefaultOrder implements WantedControls {
  WantedQuery get defaultOrder;
}

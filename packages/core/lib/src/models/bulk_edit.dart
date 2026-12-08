import 'monitor_new_items.dart';
import 'series_type.dart';
import 'tag_change.dart';

final class BulkEdit {
  const BulkEdit({
    this.monitored,
    this.qualityProfileId,
    this.tagIds,
    this.tagChange = TagChange.add,
    this.monitorNewItems,
    this.seriesType,
    this.seasonFolder,
    this.metadataProfileId,
  });

  final bool? monitored;

  final int? qualityProfileId;

  final Set<int>? tagIds;

  final TagChange tagChange;

  final MonitorNewItems? monitorNewItems;

  final SeriesType? seriesType;

  final bool? seasonFolder;

  final int? metadataProfileId;
}

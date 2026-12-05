import 'minimum_availability.dart';
import 'monitor_new_items.dart';
import 'series_type.dart';

final class ItemEdit {
  const ItemEdit({
    this.monitored,
    this.qualityProfileId,
    this.metadataProfileId,
    this.tagIds,
    this.seriesType,
    this.seasonFolder,
    this.minimumAvailability,
    this.monitorNewItems,
  });

  final bool? monitored;

  final int? qualityProfileId;

  final int? metadataProfileId;

  final Set<int>? tagIds;

  final SeriesType? seriesType;

  final bool? seasonFolder;

  final MinimumAvailability? minimumAvailability;

  final MonitorNewItems? monitorNewItems;
}

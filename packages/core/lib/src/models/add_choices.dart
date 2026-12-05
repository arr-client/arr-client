import 'minimum_availability.dart';
import 'series_type.dart';

final class AddChoices {
  const AddChoices({
    required this.rootFolderId,
    required this.qualityProfileId,
    required this.monitorOptionId,
    required this.searchNow,
    this.metadataProfileId,
    this.seriesType,
    this.seasonFolder,
    this.minimumAvailability,
    this.monitorNewItemsId,
    this.searchForCutoffUnmet = false,
    this.tagIds = const {},
  });

  final int rootFolderId;

  final int qualityProfileId;

  final String monitorOptionId;

  final bool searchNow;

  final int? metadataProfileId;

  final Set<int> tagIds;

  final SeriesType? seriesType;

  final bool? seasonFolder;

  final MinimumAvailability? minimumAvailability;

  final String? monitorNewItemsId;

  final bool searchForCutoffUnmet;
}

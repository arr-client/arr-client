import 'package:core/core.dart';

const seriesTypeChoices = [
  SeriesType.standard,
  SeriesType.daily,
  SeriesType.anime,
];

const minimumAvailabilityChoices = [
  MinimumAvailability.announced,
  MinimumAvailability.inCinemas,
  MinimumAvailability.released,
];

List<ServerOption> optionsOf(AddOptions options, ServerOptionKind kind) => [
  for (final option in options.serverOptions)
    if (option.kind == kind) option,
];

final class AddDraft {
  const AddDraft._({
    required this.kind,
    required this.rootFolderId,
    required this.qualityProfileId,
    required this.metadataProfileId,
    required this.monitorOptionId,
    required this.tagIds,
    required this.searchNow,
    required this.seriesType,
    required this.seasonFolder,
    required this.minimumAvailability,
    required this.monitorNewItemsId,
    required this.searchForCutoffUnmet,
    required this.needsMetadataProfile,
    this.gone = const {},
  });

  factory AddDraft.from(
    MediaKind kind,
    AddOptions options,
    AddChoices? remembered,
  ) => AddDraft._(
    kind: kind,
    rootFolderId: remembered?.rootFolderId,
    qualityProfileId: remembered?.qualityProfileId,
    metadataProfileId: remembered?.metadataProfileId,
    monitorOptionId: kind == MediaKind.book
        ? null
        : remembered?.monitorOptionId,
    tagIds: remembered?.tagIds ?? const {},
    searchNow: switch (kind) {
      MediaKind.artist || MediaKind.author => false,
      MediaKind.series => remembered?.searchNow ?? false,
      _ => remembered?.searchNow ?? true,
    },
    seriesType: kind != MediaKind.series
        ? null
        : seriesTypeChoices.contains(remembered?.seriesType)
        ? remembered?.seriesType
        : SeriesType.standard,
    seasonFolder: kind != MediaKind.series
        ? null
        : remembered?.seasonFolder ?? true,
    minimumAvailability: kind != MediaKind.movie
        ? null
        : minimumAvailabilityChoices.contains(remembered?.minimumAvailability)
        ? remembered?.minimumAvailability
        : MinimumAvailability.released,
    monitorNewItemsId: _hasNewItems(kind)
        ? remembered?.monitorNewItemsId
        : null,
    searchForCutoffUnmet:
        kind == MediaKind.series && (remembered?.searchForCutoffUnmet ?? false),
    needsMetadataProfile: false,
  ).fitting(options);

  static bool _hasNewItems(MediaKind kind) => switch (kind) {
    MediaKind.series ||
    MediaKind.artist ||
    MediaKind.album ||
    MediaKind.author ||
    MediaKind.book => true,
    _ => false,
  };

  final MediaKind kind;
  final int? rootFolderId;
  final int? qualityProfileId;

  final int? metadataProfileId;
  final String? monitorOptionId;
  final Set<int> tagIds;
  final bool searchNow;

  final SeriesType? seriesType;

  final bool? seasonFolder;

  final MinimumAvailability? minimumAvailability;

  final String? monitorNewItemsId;

  final bool searchForCutoffUnmet;

  final bool needsMetadataProfile;

  final Set<ServerOptionKind> gone;

  AddChoices? get choices {
    final root = rootFolderId;
    final quality = qualityProfileId;
    final monitor = monitorOptionId;
    if (root == null || quality == null || monitor == null) return null;
    if (needsMetadataProfile && metadataProfileId == null) return null;
    return AddChoices(
      rootFolderId: root,
      qualityProfileId: quality,
      monitorOptionId: monitor,
      searchNow: searchNow,
      metadataProfileId: metadataProfileId,
      tagIds: tagIds,
      seriesType: seriesType,
      seasonFolder: seasonFolder,
      minimumAvailability: minimumAvailability,
      monitorNewItemsId: monitorNewItemsId,
      searchForCutoffUnmet: searchForCutoffUnmet,
    );
  }

  AddDraft fitting(AddOptions options) {
    final missing = <ServerOptionKind>{};
    int? offered(ServerOptionKind kind, int? chosen) {
      final ids = [for (final option in optionsOf(options, kind)) option.id];
      if (ids.contains(chosen)) return chosen;
      if (chosen == null && !gone.contains(kind)) return ids.firstOrNull;
      missing.add(kind);
      return null;
    }

    final monitors = [for (final option in options.monitorOptions) option.id];
    final newItems = [
      for (final option in options.monitorNewItemsOptions) option.id,
    ];
    final tags = {
      for (final tag in optionsOf(options, ServerOptionKind.tag)) tag.id,
    };
    return _copy(
      rootFolderId: offered(ServerOptionKind.rootFolder, rootFolderId),
      qualityProfileId: offered(
        ServerOptionKind.qualityProfile,
        qualityProfileId,
      ),
      metadataProfileId: offered(
        ServerOptionKind.metadataProfile,
        metadataProfileId,
      ),
      monitorOptionId: monitors.contains(monitorOptionId)
          ? monitorOptionId
          : monitors.firstOrNull ??
                (newItems.isEmpty ? null : monitorOptionId ?? ''),
      monitorNewItemsId: !_hasNewItems(kind) || newItems.isEmpty
          ? null
          : newItems.contains(monitorNewItemsId)
          ? monitorNewItemsId
          : newItems.first,
      tagIds: tagIds.intersection(tags),
      needsMetadataProfile: optionsOf(
        options,
        ServerOptionKind.metadataProfile,
      ).isNotEmpty,
      gone: missing,
    );
  }

  AddDraft withRootFolder(int id) => _with(rootFolderId: id);
  AddDraft withQualityProfile(int id) => _with(qualityProfileId: id);
  AddDraft withMetadataProfile(int id) => _with(metadataProfileId: id);
  AddDraft withMonitorOption(String id) => _with(monitorOptionId: id);
  AddDraft withSearchNow(bool value) => _with(searchNow: value);
  AddDraft withMonitorNewItems(String id) => _with(monitorNewItemsId: id);
  AddDraft withSearchForCutoffUnmet(bool value) =>
      _with(searchForCutoffUnmet: value);
  AddDraft withSeriesType(SeriesType type) => _with(seriesType: type);
  AddDraft withSeasonFolder(bool value) => _with(seasonFolder: value);
  AddDraft withMinimumAvailability(MinimumAvailability value) =>
      _with(minimumAvailability: value);
  AddDraft withTag(int id, {required bool chosen}) =>
      _with(tagIds: chosen ? {...tagIds, id} : tagIds.difference({id}));

  AddDraft _with({
    int? rootFolderId,
    int? qualityProfileId,
    int? metadataProfileId,
    String? monitorOptionId,
    Set<int>? tagIds,
    bool? searchNow,
    SeriesType? seriesType,
    bool? seasonFolder,
    MinimumAvailability? minimumAvailability,
    String? monitorNewItemsId,
    bool? searchForCutoffUnmet,
  }) => _copy(
    rootFolderId: rootFolderId ?? this.rootFolderId,
    qualityProfileId: qualityProfileId ?? this.qualityProfileId,
    metadataProfileId: metadataProfileId ?? this.metadataProfileId,
    monitorOptionId: monitorOptionId ?? this.monitorOptionId,
    tagIds: tagIds ?? this.tagIds,
    searchNow: searchNow ?? this.searchNow,
    seriesType: seriesType ?? this.seriesType,
    seasonFolder: seasonFolder ?? this.seasonFolder,
    minimumAvailability: minimumAvailability ?? this.minimumAvailability,
    monitorNewItemsId: monitorNewItemsId ?? this.monitorNewItemsId,
    searchForCutoffUnmet: searchForCutoffUnmet ?? this.searchForCutoffUnmet,
    needsMetadataProfile: needsMetadataProfile,
    gone: gone.difference({
      if (rootFolderId != null) ServerOptionKind.rootFolder,
      if (qualityProfileId != null) ServerOptionKind.qualityProfile,
      if (metadataProfileId != null) ServerOptionKind.metadataProfile,
    }),
  );

  AddDraft _copy({
    required int? rootFolderId,
    required int? qualityProfileId,
    required int? metadataProfileId,
    required String? monitorOptionId,
    required Set<int> tagIds,
    required bool needsMetadataProfile,
    required Set<ServerOptionKind> gone,
    required String? monitorNewItemsId,
    bool? searchNow,
    bool? searchForCutoffUnmet,
    SeriesType? seriesType,
    bool? seasonFolder,
    MinimumAvailability? minimumAvailability,
  }) => AddDraft._(
    kind: kind,
    rootFolderId: rootFolderId,
    qualityProfileId: qualityProfileId,
    metadataProfileId: metadataProfileId,
    monitorOptionId: monitorOptionId,
    tagIds: tagIds,
    searchNow: searchNow ?? this.searchNow,
    seriesType: seriesType ?? this.seriesType,
    seasonFolder: seasonFolder ?? this.seasonFolder,
    minimumAvailability: minimumAvailability ?? this.minimumAvailability,
    monitorNewItemsId: monitorNewItemsId,
    searchForCutoffUnmet: searchForCutoffUnmet ?? this.searchForCutoffUnmet,
    needsMetadataProfile: needsMetadataProfile,
    gone: gone,
  );
}

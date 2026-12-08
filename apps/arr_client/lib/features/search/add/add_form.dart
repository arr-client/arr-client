import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import 'add_draft.dart';

class AddForm extends StatelessWidget {
  const AddForm({
    required this.options,
    required this.draft,
    required this.enabled,
    required this.onChanged,
    super.key,
  });

  final AddOptions options;
  final AddDraft draft;

  final bool enabled;

  final ValueChanged<AddDraft> onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final folders = optionsOf(options, ServerOptionKind.rootFolder);
    final qualities = optionsOf(options, ServerOptionKind.qualityProfile);
    final metadata = optionsOf(options, ServerOptionKind.metadataProfile);
    final tags = optionsOf(options, ServerOptionKind.tag);

    String folder(ServerOption option) => switch (option.freeSpace) {
      final free? => strings.addFolderFree(
        option.label,
        formatBytes(context, free),
      ),
      null => option.label,
    };

    Widget choice<T extends Object>({
      required String label,
      required T? value,
      required Map<T, String> items,
      required AddDraft Function(T value) set,
      Map<T, String> descriptions = const {},
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AddChoice<T>(
        label: label,
        value: value,
        items: items,
        descriptions: descriptions,
        onChanged: enabled ? (value) => onChanged(set(value)) : null,
      ),
    );

    Widget toggle(String label, bool value, AddDraft Function(bool) set) =>
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(label),
          value: value,
          onChanged: enabled ? (value) => onChanged(set(value)) : null,
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (draft.kind == MediaKind.album || draft.kind == MediaKind.book)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(
              draft.kind == MediaKind.album
                  ? strings.addForNewArtistOnly
                  : strings.addForNewAuthorOnly,
            ),
          ),
        if (folders.isNotEmpty)
          choice<int>(
            label: strings.addRootFolder,
            value: draft.rootFolderId,
            items: {for (final option in folders) option.id: folder(option)},
            set: draft.withRootFolder,
          ),
        if (qualities.isNotEmpty)
          choice<int>(
            label: strings.addQualityProfile,
            value: draft.qualityProfileId,
            items: {for (final option in qualities) option.id: option.label},
            set: draft.withQualityProfile,
          ),
        if (metadata.isNotEmpty)
          choice<int>(
            label: strings.addMetadataProfile,
            value: draft.metadataProfileId,
            items: {for (final option in metadata) option.id: option.label},
            set: draft.withMetadataProfile,
          ),
        if (options.monitorOptions.isNotEmpty)
          choice<String>(
            label: strings.addMonitor,
            value: draft.monitorOptionId,
            items: {
              for (final option in options.monitorOptions)
                option.id: option.label(context),
            },
            descriptions: {
              for (final option in options.monitorOptions)
                if (option.description case final description?)
                  option.id: description(context),
            },
            set: draft.withMonitorOption,
          ),
        if (draft.monitorNewItemsId case final newItems?)
          choice<String>(
            label: switch (draft.kind) {
              MediaKind.artist ||
              MediaKind.album => strings.addMonitorNewAlbums,
              MediaKind.author || MediaKind.book => strings.addMonitorNewBooks,
              _ => strings.addMonitorNewSeasons,
            },
            value: newItems,
            items: {
              for (final option in options.monitorNewItemsOptions)
                option.id: option.label(context),
            },
            descriptions: {
              for (final option in options.monitorNewItemsOptions)
                if (option.description case final description?)
                  option.id: description(context),
            },
            set: draft.withMonitorNewItems,
          ),
        if (draft.seriesType case final type?)
          choice<SeriesType>(
            label: strings.addSeriesType,
            value: type,
            items: {
              for (final type in seriesTypeChoices)
                type: switch (type) {
                  SeriesType.daily => strings.addSeriesTypeDaily,
                  SeriesType.anime => strings.addSeriesTypeAnime,
                  SeriesType.standard ||
                  SeriesType.unknown => strings.addSeriesTypeStandard,
                },
            },
            set: draft.withSeriesType,
          ),
        if (draft.minimumAvailability case final availability?)
          choice<MinimumAvailability>(
            label: strings.addMinimumAvailability,
            value: availability,
            items: {
              for (final value in minimumAvailabilityChoices)
                value: switch (value) {
                  MinimumAvailability.announced => strings.addAnnounced,
                  MinimumAvailability.inCinemas => strings.addInCinemas,
                  MinimumAvailability.released ||
                  MinimumAvailability.tba ||
                  MinimumAvailability.unknown => strings.addReleased,
                },
            },
            set: draft.withMinimumAvailability,
          ),
        if (draft.seasonFolder case final seasonFolder?)
          toggle(
            strings.addSeasonFolders,
            seasonFolder,
            draft.withSeasonFolder,
          ),
        toggle(
          draft.kind == MediaKind.series
              ? strings.addSearchMissingEpisodes
              : strings.addSearchNow,
          draft.searchNow,
          draft.withSearchNow,
        ),
        if (draft.kind == MediaKind.series)
          toggle(
            strings.addSearchCutoffUnmet,
            draft.searchForCutoffUnmet,
            draft.withSearchForCutoffUnmet,
          ),
        if (draft.kind == MediaKind.album && draft.searchNow)
          Text(strings.addSearchAfterArtistScan),
        if (tags.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(strings.addTags, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tag in tags)
                WrappingChip.filter(
                  label: tag.label,
                  selected: draft.tagIds.contains(tag.id),
                  onSelected: enabled
                      ? (chosen) =>
                            onChanged(draft.withTag(tag.id, chosen: chosen))
                      : null,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class AddChoice<T extends Object> extends StatelessWidget {
  const AddChoice({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.descriptions = const {},
    super.key,
  });

  final String label;
  final T? value;

  final Map<T, String> items;

  final Map<T, String> descriptions;

  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) => InputDecorator(
    decoration: InputDecoration(
      label: ExcludeSemantics(child: Text(label)),
      border: const OutlineInputBorder(),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      enabled: onChanged != null,
      helperText: descriptions[value],
      helperMaxLines: 5,
    ),
    isEmpty: value == null,
    child: Semantics(
      label: label,
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          isDense: false,
          itemHeight: null,
          selectedItemBuilder: descriptions.isEmpty
              ? null
              : (context) => [
                  for (final name in items.values)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(name),
                    ),
                ],
          items: [
            for (final MapEntry(key: item, value: name) in items.entries)
              DropdownMenuItem(
                value: item,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: switch (descriptions[item]) {
                    final description? => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name),
                        Text(
                          description,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    null => Text(name),
                  },
                ),
              ),
          ],
          onChanged: switch (onChanged) {
            final changed? => (value) {
              if (value != null) changed(value);
            },
            null => null,
          },
        ),
      ),
    ),
  );
}

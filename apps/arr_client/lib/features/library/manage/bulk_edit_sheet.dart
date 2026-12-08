library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../../search/add/add_draft.dart';
import '../../search/add/add_form.dart';

typedef BulkService = ({String name, List<String> titles});

Future<BulkEdit?> showBulkEditSheet(
  BuildContext context, {
  required List<BulkService> services,
  required List<ServerOption>? options,
  List<String> notSent = const [],
  bool series = false,
  bool authors = false,
}) => showModalBottomSheet<BulkEdit>(
  context: context,
  isScrollControlled: true,
  useRootNavigator: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => _BulkEditSheet(
    services: services,
    notSent: notSent,
    options: options,
    series: series,
    authors: authors,
  ),
);

class _BulkEditSheet extends StatefulWidget {
  const _BulkEditSheet({
    required this.services,
    required this.notSent,
    required this.options,
    required this.series,
    required this.authors,
  });

  final List<BulkService> services;
  final List<String> notSent;
  final List<ServerOption>? options;
  final bool series;
  final bool authors;

  @override
  State<_BulkEditSheet> createState() => _BulkEditSheetState();
}

enum _Monitoring { keep, on, off }

class _BulkEditSheetState extends State<_BulkEditSheet> {
  var _monitoring = _Monitoring.keep;

  var _qualityProfileId = 0;

  var _metadataProfileId = 0;

  MonitorNewItems? _monitorNewItems;
  SeriesType? _seriesType;
  bool? _seasonFolder;

  TagChange? _tagChange;
  final _tagIds = <int>{};

  bool get _several => widget.services.length > 1;

  String get _instanceName => widget.services.map((s) => s.name).join(', ');

  List<String> get _titles => [
    for (final service in widget.services) ...service.titles,
  ];

  bool get _changesTags => switch (_tagChange) {
    null => false,
    TagChange.replace => true,
    TagChange.add || TagChange.remove => _tagIds.isNotEmpty,
  };

  bool get _changesSomething =>
      _monitoring != _Monitoring.keep ||
      _qualityProfileId != 0 ||
      _metadataProfileId != 0 ||
      _changesTags ||
      _monitorNewItems != null ||
      _seriesType != null ||
      _seasonFolder != null;

  Map<int, String> _of(ServerOptionKind kind) => {
    for (final option in widget.options ?? const <ServerOption>[])
      if (option.kind == kind) option.id: option.label,
  };

  Future<void> _confirm() async {
    final strings = AppLocalizations.of(context);
    final count = _titles.length;
    final qualities = _of(ServerOptionKind.qualityProfile);
    final metadata = _of(ServerOptionKind.metadataProfile);
    final tags = _of(ServerOptionKind.tag);
    final names = [for (final id in _tagIds) tags[id] ?? '$id'].join(', ');
    final tagChange = _changesTags ? _tagChange : null;
    final change = BulkEdit(
      monitored: switch (_monitoring) {
        _Monitoring.keep => null,
        _Monitoring.on => true,
        _Monitoring.off => false,
      },
      qualityProfileId: _qualityProfileId == 0 ? null : _qualityProfileId,
      tagIds: tagChange == null ? null : Set.unmodifiable(_tagIds),
      tagChange: tagChange ?? TagChange.add,
      metadataProfileId: widget.authors && _metadataProfileId != 0
          ? _metadataProfileId
          : null,
      monitorNewItems: widget.series || widget.authors
          ? _monitorNewItems
          : null,
      seriesType: widget.series ? _seriesType : null,
      seasonFolder: widget.series ? _seasonFolder : null,
    );
    final summary = [
      if (change.monitored case final monitored?)
        monitored ? strings.bulkWillMonitor : strings.bulkWillNotMonitor,
      if (qualities[change.qualityProfileId] case final name?)
        strings.bulkWillUseProfile(name),
      if (metadata[change.metadataProfileId] case final name?)
        strings.bulkWillUseMetadataProfile(name),
      if (change.seriesType case final type?)
        strings.bulkWillSetSeriesType(_seriesTypeLabel(strings, type)),
      if (change.monitorNewItems case final newItems?)
        widget.authors
            ? strings.bulkWillMonitorNewBooks(_newBooks(strings, newItems))
            : newItems == MonitorNewItems.all
            ? strings.bulkWillMonitorNewAll
            : strings.bulkWillMonitorNewNone,
      if (change.seasonFolder case final folders?)
        folders
            ? strings.bulkWillUseSeasonFolders
            : strings.bulkWillNotUseSeasonFolders,
      if (tagChange != null)
        switch (tagChange) {
          TagChange.add => strings.bulkWillAddTags(names),
          TagChange.remove => strings.bulkWillRemoveTags(names),
          TagChange.replace when _tagIds.isEmpty => strings.bulkWillClearTags,
          TagChange.replace => strings.bulkWillReplaceTags(names),
        },
      if (widget.series || widget.authors) strings.bulkFilesStay,
    ].join('\n');

    final confirmed = await showConfirmDialog(
      context,
      title: strings.bulkConfirmTitle(count),
      target: count == 1 && widget.notSent.isEmpty
          ? '${_titles.single}\n'
                '${strings.itemOnService(_instanceName)}'
          : [
              for (final service in widget.services)
                strings.bulkListed(service.titles.length, service.name),
              ...widget.notSent,
            ].join('\n'),
      consequence: change.metadataProfileId == null
          ? summary
          : '$summary\n${strings.bulkMetadataProfileWarning}',
      options: count == 1 ? null : Text(_titles.join('\n')),
      confirmLabel: strings.bulkConfirm(count),
      destructive: false,
    );
    if (confirmed && mounted) Navigator.pop(context, change);
  }

  static String _newBooks(AppLocalizations strings, MonitorNewItems choice) =>
      switch (choice) {
        MonitorNewItems.all => strings.editMonitorNewBooksAll,
        MonitorNewItems.newOnes => strings.editMonitorNewBooksNew,
        MonitorNewItems.none ||
        MonitorNewItems.unknown => strings.editMonitorNewBooksNone,
      };

  static String _seriesTypeLabel(AppLocalizations strings, SeriesType type) =>
      switch (type) {
        SeriesType.daily => strings.addSeriesTypeDaily,
        SeriesType.anime => strings.addSeriesTypeAnime,
        SeriesType.standard ||
        SeriesType.unknown => strings.addSeriesTypeStandard,
      };

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final qualities = _of(ServerOptionKind.qualityProfile);
    final metadata = _of(ServerOptionKind.metadataProfile);
    final tags = _of(ServerOptionKind.tag);

    Widget choice<T extends Object>({
      required String label,
      required T value,
      required Map<T, String> items,
      required void Function(T value) set,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AddChoice<T>(
        label: label,
        value: value,
        items: items,
        onChanged: (value) => setState(() => set(value)),
      ),
    );

    Widget optional<T extends Object>({
      required String label,
      required T? value,
      required Map<T, String> items,
      required void Function(T? value) set,
    }) {
      final keys = items.keys.toList();
      return choice<int>(
        label: label,
        value: value == null ? 0 : keys.indexOf(value) + 1,
        items: {
          0: strings.bulkNoChange,
          for (var i = 0; i < keys.length; i++) i + 1: items[keys[i]]!,
        },
        set: (index) => set(index == 0 ? null : keys[index - 1]),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              strings.bulkTitle(_titles.length, _instanceName),
              style: theme.textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 16),
          if (_several) ...[
            Text(strings.bulkSharedOnly),
            const SizedBox(height: 16),
          ] else if (widget.options == null) ...[
            Text(strings.libraryOptionsFailed(_instanceName)),
            const SizedBox(height: 16),
          ],
          choice<_Monitoring>(
            label: strings.libraryFilterMonitoring,
            value: _monitoring,
            items: {
              _Monitoring.keep: strings.bulkNoChange,
              _Monitoring.on: strings.bulkMonitor,
              _Monitoring.off: strings.bulkUnmonitor,
            },
            set: (value) => _monitoring = value,
          ),
          if (widget.series) ...[
            optional<MonitorNewItems>(
              label: strings.addMonitorNewSeasons,
              value: _monitorNewItems,
              items: {
                MonitorNewItems.all: strings.editMonitorNewAll,
                MonitorNewItems.none: strings.editMonitorNewNone,
              },
              set: (value) => _monitorNewItems = value,
            ),
            optional<SeriesType>(
              label: strings.addSeriesType,
              value: _seriesType,
              items: {
                for (final type in seriesTypeChoices)
                  type: _seriesTypeLabel(strings, type),
              },
              set: (value) => _seriesType = value,
            ),
            optional<bool>(
              label: strings.addSeasonFolders,
              value: _seasonFolder,
              items: {
                true: strings.bulkSeasonFoldersOn,
                false: strings.bulkSeasonFoldersOff,
              },
              set: (value) => _seasonFolder = value,
            ),
          ],
          if (widget.authors)
            optional<MonitorNewItems>(
              label: strings.addMonitorNewBooks,
              value: _monitorNewItems,
              items: {
                for (final choice in const [
                  MonitorNewItems.all,
                  MonitorNewItems.none,
                  MonitorNewItems.newOnes,
                ])
                  choice: _newBooks(strings, choice),
              },
              set: (value) => _monitorNewItems = value,
            ),
          if (qualities.isNotEmpty)
            choice<int>(
              label: strings.addQualityProfile,
              value: _qualityProfileId,
              items: {0: strings.bulkNoChange, ...qualities},
              set: (value) => _qualityProfileId = value,
            ),
          if (widget.authors && metadata.isNotEmpty) ...[
            choice<int>(
              label: strings.addMetadataProfile,
              value: _metadataProfileId,
              items: {0: strings.bulkNoChange, ...metadata},
              set: (value) => _metadataProfileId = value,
            ),
            if (_metadataProfileId != 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(strings.bulkMetadataProfileWarning),
              ),
          ],
          if (tags.isNotEmpty) ...[
            choice<int>(
              label: strings.addTags,
              value: switch (_tagChange) {
                null => 0,
                final change => change.index + 1,
              },
              items: {
                0: strings.bulkNoChange,
                TagChange.add.index + 1: strings.bulkAddTags,
                TagChange.remove.index + 1: strings.bulkRemoveTags,
                TagChange.replace.index + 1: strings.bulkReplaceTags,
              },
              set: (value) =>
                  _tagChange = value == 0 ? null : TagChange.values[value - 1],
            ),
            if (_tagChange != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final MapEntry(key: id, value: label) in tags.entries)
                      WrappingChip.filter(
                        label: label,
                        selected: _tagIds.contains(id),
                        onSelected: (chosen) => setState(
                          () => chosen ? _tagIds.add(id) : _tagIds.remove(id),
                        ),
                      ),
                  ],
                ),
              ),
          ],
          FilledButton(
            onPressed: _changesSomething ? _confirm : null,
            child: Text(strings.bulkReview),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(UiLocalizations.of(context).cancel),
          ),
        ],
      ),
    );
  }
}

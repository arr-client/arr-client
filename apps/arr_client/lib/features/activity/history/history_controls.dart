library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import 'activity_feed.dart';
import 'history_filter_controller.dart';
import 'history_kinds.dart';

bool hasHistoryControls(FeedState<Object?> feed) => feed.sources.any(
  (source) =>
      source.instance.capability(CapabilityKind.history) is HistoryControls,
);

List<HistoryEventType> historyKinds(FeedState<Object?> feed) {
  final offered = {
    for (final source in feed.sources)
      if (source.instance.capability(CapabilityKind.history)
          case final HistoryControls controls)
        ...controls.kinds,
  };
  return [
    for (final type in HistoryEventType.values)
      if (offered.contains(type)) type,
  ];
}

class HistoryControlsBar extends ConsumerWidget {
  const HistoryControlsBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final feed = ref.watch(historyFeedProvider);
    if (!hasHistoryControls(feed)) return const SizedBox.shrink();
    final filter = ref.watch(historyFilterProvider);
    final controller = ref.read(historyFilterProvider.notifier);
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    final colors = ItemStateColors.ofContext(context);

    Widget kind(HistoryEventType? type) {
      final style = type == null ? null : historyKindStyle(strings, type);
      final tone = switch (style?.state) {
        final state? => colors.of(state),
        null => null,
      };
      return ChoiceChip(
        avatar: style == null ? null : Icon(style.icon, color: tone?.accent),
        label: Text(style?.label ?? strings.historyFilterAll),
        selected: filter.eventType == type,
        onSelected: (_) => controller.set(
          type == null
              ? filter.copyWith(clearEventType: true)
              : filter.copyWith(eventType: type),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(margin, 0, margin, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            container: true,
            explicitChildNodes: true,
            label: strings.historyFilterKinds,
            child: Wrap(
              spacing: 8,
              children: [
                kind(null),
                for (final type in historyKinds(feed)) kind(type),
              ],
            ),
          ),
          FilterButtons(
            count: filter.sheetCount,
            empty: filter.isEmpty,
            onOpen: () => unawaited(showHistoryFilters(context)),
            onClear: () => controller.set(const HistoryFilter()),
          ),
        ],
      ),
    );
  }
}

class BlocklistControlsBar extends ConsumerWidget {
  const BlocklistControlsBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(blocklistFeedProvider);
    if (!hasHistoryControls(feed)) return const SizedBox.shrink();
    final filter = ref.watch(blocklistFilterProvider);
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    return Padding(
      padding: EdgeInsets.fromLTRB(margin, 0, margin, 0),
      child: FilterButtons(
        count: filter.count,
        empty: filter.isEmpty,
        onOpen: () => unawaited(showBlocklistFilters(context)),
        onClear: () => ref
            .read(blocklistFilterProvider.notifier)
            .set(const BlocklistFilter()),
      ),
    );
  }
}

class FilterButtons extends StatelessWidget {
  const FilterButtons({
    required this.count,
    required this.empty,
    required this.onOpen,
    required this.onClear,
    super.key,
  });

  final int count;

  final bool empty;

  final VoidCallback onOpen;

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
          icon: const Icon(Icons.filter_list),
          label: Text(strings.historyFilterButton(count)),
          onPressed: onOpen,
        ),
        if (!empty)
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: onClear,
            child: Text(strings.historyFilterClear),
          ),
      ],
    );
  }
}

Future<void> showHistoryFilters(BuildContext context) =>
    _show(context, (context) => const _HistorySheet());

Future<void> showBlocklistFilters(BuildContext context) =>
    _show(context, (context) => const _BlocklistSheet());

Future<void> _show(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: builder,
    );

class _Frame extends StatelessWidget {
  const _Frame({
    required this.title,
    required this.children,
    required this.onClear,
  });

  final String title;

  final List<Widget> children;

  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = screenMargin(constraints.maxWidth);
        return SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              margin,
              0,
              margin,
              16 + MediaQuery.viewPaddingOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: theme.textTheme.titleLarge),
                ),
                ...children,
                const SizedBox(height: 16),
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  spacing: 8,
                  overflowAlignment: OverflowBarAlignment.end,
                  children: [
                    TextButton(
                      onPressed: onClear,
                      child: Text(strings.historyFilterClear),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(strings.historyFilterShow),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

Widget _heading(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.only(top: 16, bottom: 8),
  child: Semantics(
    header: true,
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  ),
);

Set<T> _toggled<T>(Set<T> set, T value, bool on) =>
    on ? {...set, value} : set.difference({value});

class _HistorySheet extends ConsumerWidget {
  const _HistorySheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final filter = ref.watch(historyFilterProvider);
    final controller = ref.read(historyFilterProvider.notifier);
    final choices = ref.watch(historyChoicesProvider);
    final feed = ref.watch(historyFeedProvider);
    final others = feed.sources.any(
      (source) =>
          source.instance.capability(CapabilityKind.history)
              is! HistoryControls,
    );

    Widget chips(
      List<HistoryChoice> values,
      Set<int> chosen,
      ValueChanged<Set<int>> onChanged,
    ) => Wrap(
      spacing: 8,
      children: [
        for (final value in values)
          FilterChip(
            label: Text(value.name),
            selected: chosen.contains(value.id),
            onSelected: (on) => onChanged(_toggled(chosen, value.id, on)),
          ),
      ],
    );

    final List<Widget> sections = switch (choices) {
      AsyncData(value: Ok(:final value)) => [
        if (value.qualities.isNotEmpty) ...[
          _heading(context, strings.historyFilterQuality),
          chips(
            value.qualities,
            filter.qualities,
            (qualities) =>
                controller.set(filter.copyWith(qualities: qualities)),
          ),
        ],
        if (value.languages.isNotEmpty) ...[
          _heading(context, strings.historyFilterLanguages),
          chips(
            value.languages,
            filter.languages,
            (languages) =>
                controller.set(filter.copyWith(languages: languages)),
          ),
        ],
        if (value.series.isNotEmpty) ...[
          _heading(context, strings.historyFilterSeries),
          for (final series in value.series)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: filter.series.contains(series.ref),
              title: Text(series.name),
              onChanged: (on) => controller.set(
                filter.copyWith(
                  series: _toggled(filter.series, series.ref, on ?? false),
                ),
              ),
            ),
        ],
      ],
      AsyncData(value: Err(:final error)) => [
        _failed(context, ref, failureMessage(context, error)),
      ],
      AsyncError() => [
        _failed(context, ref, strings.historyFilterChoicesFailed),
      ],
      _ => [
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: LinearProgressIndicator(
            semanticsLabel: UiLocalizations.of(context).loading,
          ),
        ),
      ],
    };

    return _Frame(
      title: strings.historyFilterTitle,
      onClear: filter.isEmpty
          ? null
          : () => controller.set(const HistoryFilter()),
      children: [
        ...sections,
        if (others)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(strings.historyFilterServicesNote),
          ),
      ],
    );
  }

  Widget _failed(BuildContext context, WidgetRef ref, String message) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Semantics(liveRegion: true, child: Text(message)),
      ),
      Align(
        alignment: AlignmentDirectional.centerEnd,
        child: TextButton(
          onPressed: () => ref.invalidate(historyChoicesProvider),
          child: Text(UiLocalizations.of(context).retry),
        ),
      ),
    ],
  );
}

class _BlocklistSheet extends ConsumerWidget {
  const _BlocklistSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final filter = ref.watch(blocklistFilterProvider);
    final controller = ref.read(blocklistFilterProvider.notifier);
    final choices = ref.watch(historyChoicesProvider);
    final feed = ref.watch(blocklistFeedProvider);
    final others = feed.sources.any(
      (source) =>
          source.instance.capability(CapabilityKind.history)
              is! HistoryControls,
    );

    final series = switch (choices) {
      AsyncData(value: Ok(:final value)) => value.series,
      _ => const <SeriesChoice>[],
    };
    final names = {for (final choice in series) choice.ref: choice.name};
    final shown = [
      ...series,
      for (final ref in filter.series)
        if (!names.containsKey(ref)) (ref: ref, name: '${ref.remoteId}'),
    ];

    return _Frame(
      title: strings.blocklistFilterTitle,
      onClear: filter.isEmpty
          ? null
          : () => controller.set(const BlocklistFilter()),
      children: [
        _heading(context, strings.historyFilterProtocol),
        Wrap(
          spacing: 8,
          children: [
            for (final protocol in const [
              DownloadProtocol.torrent,
              DownloadProtocol.usenet,
            ])
              FilterChip(
                label: Text(
                  protocol == DownloadProtocol.torrent
                      ? strings.queueTorrent
                      : strings.queueUsenet,
                ),
                selected: filter.protocols.contains(protocol),
                onSelected: (on) => controller.set(
                  filter.copyWith(
                    protocols: _toggled(filter.protocols, protocol, on),
                  ),
                ),
              ),
          ],
        ),
        if (shown.isNotEmpty) ...[
          _heading(context, strings.historyFilterSeries),
          for (final choice in shown)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: filter.series.contains(choice.ref),
              title: Text(choice.name),
              onChanged: (on) => controller.set(
                filter.copyWith(
                  series: _toggled(filter.series, choice.ref, on ?? false),
                ),
              ),
            ),
        ] else if (choices is AsyncLoading)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: LinearProgressIndicator(
              semanticsLabel: UiLocalizations.of(context).loading,
            ),
          ),
        if (others)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(strings.historyFilterServicesNote),
          ),
      ],
    );
  }
}

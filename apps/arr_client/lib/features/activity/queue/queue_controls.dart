library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import 'queue_controller.dart';
import 'queue_labels.dart';
import 'queue_view_controller.dart';

class QueueControlsBar extends ConsumerWidget {
  const QueueControlsBar({
    required this.view,
    required this.onSelect,
    required this.onRefresh,
    this.onlyLook = false,
    super.key,
  });

  final QueueView view;

  final VoidCallback onSelect;

  final VoidCallback onRefresh;

  final bool onlyLook;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final controller = ref.read(queueViewProvider.notifier);
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    final order = queueOrderName(strings, view.sort, view.ascending);
    final filters = strings.queueFilterButton(view.filter.count);
    final alerts = ref.watch(queueAlertsProvider);
    final statuses = view.filter.statuses;
    final looking = statuses.contains(QueueStatusFilter.warning);
    final showChip = alerts.count > 0 || alerts.seen > 0 || looking;
    return Padding(
      padding: EdgeInsets.fromLTRB(margin, 8, margin, 0),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (showChip)
              WrappingChip.filter(
                label: strings.queueNeedsLook(alerts.count),
                semanticsLabel: strings.queueNeedsLookSpoken(alerts.count),
                selected: looking,
                onSelected: (on) => controller.filter(
                  view.filter.copyWith(
                    statuses: on ? {QueueStatusFilter.warning} : const {},
                  ),
                ),
              ),
            MenuAnchor(
              crossAxisUnconstrained: false,
              style: MenuStyle(
                maximumSize: WidgetStatePropertyAll(
                  Size(
                    MediaQuery.sizeOf(context).width - margin * 2,
                    double.infinity,
                  ),
                ),
              ),
              menuChildren: [
                if (!onlyLook)
                  SubmenuButton(
                    leadingIcon: const Icon(Icons.sort),
                    menuChildren: [
                      for (final (sort, ascending) in queueOrders)
                        MenuItemButton(
                          leadingIcon: Icon(
                            sort == view.sort && ascending == view.ascending
                                ? Icons.check
                                : null,
                          ),
                          onPressed: () => unawaited(
                            controller.sortBy(sort, ascending: ascending),
                          ),
                          child: Text(
                            queueOrderName(strings, sort, ascending),
                            semanticsLabel:
                                sort == view.sort && ascending == view.ascending
                                ? '${queueOrderName(strings, sort, ascending)}'
                                      ', ${strings.queueChosen}'
                                : queueOrderName(strings, sort, ascending),
                          ),
                        ),
                    ],
                    child: Text(
                      strings.queueSortButton(order),
                      semanticsLabel:
                          '${strings.queueSortMenu}: '
                          '${strings.queueSortButton(order)}',
                    ),
                  ),
                if (!onlyLook)
                  MenuItemButton(
                    leadingIcon: const Icon(Icons.filter_list),
                    onPressed: () => unawaited(showQueueFilters(context)),
                    child: Text(filters),
                  ),
                MenuItemButton(
                  leadingIcon: const Icon(Icons.checklist),
                  onPressed: onSelect,
                  child: Text(strings.queueSelect),
                ),
                MenuItemButton(
                  leadingIcon: const Icon(Icons.refresh),
                  onPressed: onRefresh,
                  child: Text(strings.queueRefresh),
                ),
              ],
              builder: (context, menu, _) => OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
                icon: const Icon(Icons.more_horiz),
                label: Text(
                  strings.queueMore,
                  semanticsLabel: strings.queueMoreSpoken,
                ),
                onPressed: () => menu.isOpen ? menu.close() : menu.open(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showQueueFilters(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => const _FilterSheet(),
    );

class _FilterSheet extends ConsumerWidget {
  const _FilterSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final view = ref.watch(queueViewProvider);
    final controller = ref.read(queueViewProvider.notifier);
    final filter = view.filter;
    final items = [
      for (final queue in ref.watch(queueProvider).queues) ...?queue.items,
    ];
    final choices = QueueChoices.of(items);
    final shown = view.apply(items, (item) => item).length;

    Set<T> toggled<T>(Set<T> set, T value, bool on) =>
        on ? {...set, value} : set.difference({value});

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Semantics(
        header: true,
        child: Text(text, style: theme.textTheme.titleSmall),
      ),
    );

    Widget chips<T>(
      List<T> values,
      Set<T> chosen,
      String Function(T value) name,
      ValueChanged<Set<T>> onChanged,
    ) => Wrap(
      spacing: 8,
      children: [
        for (final value in {...values, ...chosen})
          WrappingChip.filter(
            label: name(value),
            selected: chosen.contains(value),
            onSelected: (on) => onChanged(toggled(chosen, value, on)),
          ),
      ],
    );

    final seriesNames = {
      for (final entry in choices.series.entries)
        entry.key: entry.value.isEmpty ? strings.queueUntitled : entry.value,
    };
    final seriesOrder = seriesNames.keys.toList()
      ..sort(
        (a, b) => seriesNames[a]!.toLowerCase().compareTo(
          seriesNames[b]!.toLowerCase(),
        ),
      );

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
                  child: Text(
                    strings.queueFilterTitle,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                heading(strings.queueFilterStatus),
                chips(
                  QueueStatusFilter.values,
                  filter.statuses,
                  (status) => queueStatusFilterName(strings, status),
                  (statuses) =>
                      controller.filter(filter.copyWith(statuses: statuses)),
                ),
                if (choices.protocols.isNotEmpty ||
                    filter.protocols.isNotEmpty) ...[
                  heading(strings.queueProtocol),
                  chips(
                    choices.protocols,
                    filter.protocols,
                    (protocol) =>
                        queueProtocolLabel(strings, protocol) ??
                        strings.queueStateUnknown,
                    (protocols) => controller.filter(
                      filter.copyWith(protocols: protocols),
                    ),
                  ),
                ],
                if (choices.qualities.isNotEmpty ||
                    filter.qualities.isNotEmpty) ...[
                  heading(strings.queueQuality),
                  chips(
                    choices.qualities,
                    filter.qualities,
                    (quality) => quality,
                    (qualities) => controller.filter(
                      filter.copyWith(qualities: qualities),
                    ),
                  ),
                ],
                if (choices.languages.isNotEmpty ||
                    filter.languages.isNotEmpty) ...[
                  heading(strings.queueLanguages),
                  chips(
                    choices.languages,
                    filter.languages,
                    (language) => language,
                    (languages) => controller.filter(
                      filter.copyWith(languages: languages),
                    ),
                  ),
                ],
                if (seriesOrder.isNotEmpty) ...[
                  heading(strings.queueSeries),
                  for (final series in seriesOrder)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: filter.series.contains(series),
                      title: Text(seriesNames[series]!),
                      onChanged: (on) => controller.filter(
                        filter.copyWith(
                          series: toggled(filter.series, series, on ?? false),
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: filter.includeUnknownSeries,
                  title: Text(strings.queueIncludeUnknown),
                  subtitle: Text(strings.queueIncludeUnknownNote),
                  onChanged: (on) => controller.filter(
                    filter.copyWith(includeUnknownSeries: on),
                  ),
                ),
                const SizedBox(height: 16),
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  spacing: 8,
                  overflowAlignment: OverflowBarAlignment.end,
                  children: [
                    TextButton(
                      onPressed: filter.isEmpty
                          ? null
                          : () => controller.filter(const QueueFilter()),
                      child: Text(strings.queueClearFilters),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(strings.queueShowResults(shown)),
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

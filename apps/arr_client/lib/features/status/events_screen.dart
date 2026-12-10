library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/service_answer.dart';
import '../home/home_section.dart';
import 'event_details.dart';
import 'event_style.dart';
import 'events_controller.dart';
import 'status_logic.dart';
import 'status_row.dart';
import 'status_text.dart';
import 'system_page.dart';

class EventsScreen extends ConsumerWidget {
  const EventsScreen({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    return SystemPage(
      instanceId: instanceId,
      title: strings.sysEventsTitle,
      onRefresh: (ref) =>
          ref.read(eventsProvider(instanceId).notifier).refresh(),
      slivers: (context, ref) {
        final state = ref.watch(eventsProvider(instanceId));
        final notifier = ref.read(eventsProvider(instanceId).notifier);
        final name = ref.watch(
          scopeProvider.select(
            (scope) => scope?.instance(instanceId)?.instance.name ?? '',
          ),
        );
        final entries = state.entries ?? const <ServerLogEntry>[];
        final margin = pageMargin(context);
        return [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: margin.add(const EdgeInsets.only(top: 8)),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final filter in EventFilter.values)
                        WrappingChip.choice(
                          key: ValueKey(filter),
                          label: _filterLabel(strings, filter),
                          selected: state.filter == filter,
                          onSelected: (_) => unawaited(notifier.choose(filter)),
                        ),
                    ],
                  ),
                ),
                ...homeServiceStates<ServerLogEntry>(context, [
                  ServiceAnswer<ServerLogEntry>(
                    instanceId: instanceId,
                    name: name,
                    loading: state.refreshing,
                    value: state.entries,
                    failure: state.failure,
                  ),
                ], onRetry: (_) => unawaited(notifier.refresh())),
                if (state.entries != null && state.failure == null)
                  Padding(
                    padding: margin.add(
                      const EdgeInsets.only(top: 12, bottom: 4),
                    ),
                    child: Text(
                      entries.isEmpty
                          ? strings.sysEventsEmpty
                          : strings.sysEventsCount(entries.length, state.total),
                    ),
                  ),
              ],
            ),
          ),
          SliverPadding(
            padding: margin,
            sliver: SliverList.builder(
              itemCount: entries.length,
              itemBuilder: (context, index) => EventRow(
                key: ValueKey(entries[index].id),
                entry: entries[index],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: margin.add(const EdgeInsets.only(top: 8)),
              child: _Footer(state: state, notifier: notifier),
            ),
          ),
        ];
      },
    );
  }
}

String _filterLabel(AppLocalizations strings, EventFilter filter) =>
    switch (filter) {
      EventFilter.warn => strings.sysFilterWarn,
      EventFilter.error => strings.sysFilterError,
      EventFilter.all => strings.sysFilterAll,
    };

class _Footer extends StatelessWidget {
  const _Footer({required this.state, required this.notifier});

  final EventsState state;
  final EventsController notifier;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    if (state.moreFailure != null) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: FilledButton.tonal(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => unawaited(notifier.loadMore()),
          child: Text(strings.sysEventsRetryOlder),
        ),
      );
    }
    if (state.loadingMore) return const LinearProgressIndicator();
    if (state.hasMore) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: FilledButton.tonal(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => unawaited(notifier.loadMore()),
          child: Text(strings.sysEventsMore),
        ),
      );
    }
    if (state.cutOff) return Text(strings.sysEventsCapped(state.cutAt));
    return const SizedBox.shrink();
  }
}

class EventRow extends StatelessWidget {
  const EventRow({required this.entry, super.key});

  final ServerLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final style = eventStyle(context, strings, entry.level);
    final message = entry.message.isEmpty
        ? strings.sysEventNoMessage
        : preview(boundedText(entry.message, cap: 400));
    final time = entry.time;
    final when = time == null ? entry.timeText : whenText(context, time);
    final lines = [?when, ?entry.logger];
    return StatusRow(
      colors: style.colors,
      icon: style.icon,
      word: style.word,
      title: message,
      lines: lines,
      sentence: [style.word, message, ?when].join('. '),
      onTap: () => unawaited(showEventDetails(context, entry)),
    );
  }
}

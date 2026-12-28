import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'calendar_data.dart';
import 'calendar_options_data.dart';
import 'calendar_tiles.dart';
import 'merge.dart';
import 'not_in_library_data.dart';
import 'service_answer.dart';
import 'today.dart';

const pinnedFilterUpTo = 1.3;

class CalendarPage<T> extends ConsumerWidget {
  const CalendarPage({
    required this.provider,
    required this.hidden,
    required this.onHiddenChanged,
    required this.builder,
    this.leading = const [],
    this.chips = const [],
    this.controller,
    this.range,
    super.key,
  });

  final DateRange? range;

  final List<Widget> chips;

  final ScrollController? controller;

  final NotifierProvider<CalendarReadNotifier<T>, ServiceAnswers<T>?> provider;

  final Set<String> hidden;
  final ValueChanged<Set<String>> onHiddenChanged;

  final List<Widget> leading;

  final List<Widget> Function(CalendarContent<T> content) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final answers = ref.watch(provider);
    final loading = Padding(
      padding: const EdgeInsets.all(32),
      child: Center(
        child: CircularProgressIndicator(
          semanticsLabel: UiLocalizations.of(context).loading,
        ),
      ),
    );
    final shown = <ServiceAnswer<T>>[
      for (final answer in answers ?? <ServiceAnswer<T>>[])
        if (!hidden.contains(answer.instanceId)) answer,
    ];
    final options = ref.watch(calendarOptionsProvider);
    final span = range;
    final withUnlisted = span != null && options.showNotInLibrary;
    final unlisted = withUnlisted ? ref.watch(notInLibraryProvider) : null;
    final content = CalendarContent<T>(
      shown,
      several: (answers?.length ?? 0) > 1,
      options: options,
      now: ref.watch(nowProvider),
      unlisted: withUnlisted
          ? unlistedByDay(
              unlisted,
              [
                for (final answer in answers ?? <ServiceAnswer<T>>[])
                  for (final value in answer.value ?? <T>[])
                    if (value is CalendarEvent) value,
              ],
              from: span.from,
              to: span.to,
            )
          : const {},
    );

    final filter = answers != null && (answers.length > 1 || chips.isNotEmpty)
        ? _Filter(
            services: answers.length > 1
                ? [
                    for (final answer in answers)
                      (answer.instanceId, answer.name),
                  ]
                : const [],
            chips: answers.isEmpty ? const [] : chips,
            hidden: hidden,
            onChanged: onHiddenChanged,
          )
        : null;
    final pinned =
        filter != null &&
        chips.isNotEmpty &&
        MediaQuery.textScalerOf(context).scale(14) / 14 <= pinnedFilterUpTo;

    final rows = <Widget>[
      if (filter != null && !pinned) filter,
      ...leading,
      if (answers == null)
        loading
      else if (answers.isEmpty)
        CalendarNote(strings.notOffered)
      else if (shown.isEmpty)
        CalendarNote(strings.calendarAllHidden)
      else ...[
        for (final answer in shown)
          if (answer.failure != null)
            ServiceNotice<T>(
              answer: answer,
              onRetry: () => unawaited(
                ref
                    .read(provider.notifier)
                    .reload(instanceId: answer.instanceId),
              ),
            ),
        if (shown.every((answer) => answer.loading && answer.value == null))
          loading
        else ...[
          if (shown.any((answer) => answer.loading))
            LinearProgressIndicator(
              semanticsLabel: UiLocalizations.of(context).loading,
            ),
          if (shown.any((answer) => answer.value != null)) ...builder(content),
        ],
      ],
    ];

    final list = RefreshIndicator(
      onRefresh: () => Future.wait([
        ref.read(provider.notifier).reload(),
        if (withUnlisted) ref.read(notInLibraryProvider.notifier).reload(),
      ]),
      child: ListView.builder(
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(
          bottom: 16 + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: rows.length,
        itemBuilder: (context, index) => rows[index],
      ),
    );
    return pinned
        ? Column(
            children: [
              filter,
              Expanded(child: list),
            ],
          )
        : list;
  }
}

final class CalendarContent<T> {
  const CalendarContent(
    this.answers, {
    required this.several,
    required this.options,
    required this.now,
    this.unlisted = const {},
  });

  final Map<DateTime, List<UnlistedRelease>> unlisted;

  final ServiceAnswers<T> answers;

  final bool several;

  final CalendarOptions options;

  final DateTime now;

  List<DatedRelease> listed(List<DatedRelease> day) =>
      options.collapse ? collapsedReleases(day) : day;

  bool get isReading => answers.any((answer) => answer.loading);

  bool get isComplete =>
      answers.every((answer) => answer.value != null && answer.failure == null);
}

class _Filter extends StatelessWidget {
  const _Filter({
    required this.services,
    required this.chips,
    required this.hidden,
    required this.onChanged,
  });

  final List<(String, String)> services;
  final List<Widget> chips;
  final Set<String> hidden;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    final group = Semantics(
      container: true,
      label: AppLocalizations.of(context).calendarFilter,
      explicitChildNodes: true,
      child: Wrap(
        spacing: 8,
        children: [
          for (final (id, name) in services)
            WrappingChip.filter(
              label: name,
              selected: !hidden.contains(id),
              onSelected: (selected) => onChanged(
                selected ? ({...hidden}..remove(id)) : {...hidden, id},
              ),
            ),
        ],
      ),
    );
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: screenMargin(MediaQuery.sizeOf(context).width),
        vertical: 4,
      ),
      child: chips.isEmpty
          ? group
          : Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [...chips, if (services.isNotEmpty) group],
            ),
    );
  }
}

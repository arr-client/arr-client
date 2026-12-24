library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/navigation/destinations.dart';
import '../../../app/navigation/locations.dart';
import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../../calendar/calendar_data.dart';
import '../../calendar/calendar_screen.dart';
import '../../calendar/calendar_tiles.dart';
import '../../calendar/service_answer.dart';
import '../../calendar/today.dart';
import '../home_data.dart';
import '../home_section.dart';
import 'dashboard_logic.dart';
import 'movie_logic.dart';

const bookRailDays = 14;

const bookRailLimit = 20;

class BookRecentRail extends ConsumerWidget {
  const BookRecentRail({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final answers = ref.watch(recentlyAddedProvider)?.forInstance(instanceId);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final now = ref.read(clockProvider)();
    final read = withInterruptions(answers);
    final imports = newForYou(
      [for (final answer in read) ...?answer.value],
      now,
      days: bookRailDays,
      limit: bookRailLimit,
    );
    final artwork = ref
        .watch(scopeProvider)
        ?.instance(instanceId)
        ?.context
        .artwork;
    return _RailSection(
      answers: read,
      count: imports.length,
      title: strings.homeRecentlyAdded,
      onRetry: (id) => unawaited(
        ref.read(recentlyAddedProvider.notifier).reload(instanceId: id),
      ),
      onSeeAll: () => context.go(destinationLocation(AppDestination.library)),
      itemBuilder: (context, index, width) {
        final item = imports[index];
        final itemRef = item.itemRef;
        return PosterCard(
          key: ValueKey((index, item.importedAt, item.title)),
          kind: MediaKind.book,
          images: item.images,
          artwork: artwork,
          title: item.title,
          width: width,
          reason: strings.bookRailArrived(
            formatCompactWhen(context, item.importedAt, now: now),
          ),
          chip: _chip(context, ItemState.downloaded),
          index: index,
          count: imports.length,
          onTap: itemRef == null
              ? null
              : () => openItem(context, ref, itemRef, item.title),
        );
      },
    );
  }
}

class BookComingSoonRail extends ConsumerWidget {
  const BookComingSoonRail({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final provider = calendarEventsProvider(upcomingRange(today));
    final answers = ref.watch(provider)?.forInstance(instanceId);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final now = ref.read(clockProvider)();
    final releases = upcomingReleases(
      [for (final answer in answers) ...?answer.value],
      today,
      limit: bookRailLimit,
    );
    final artwork = ref
        .watch(scopeProvider)
        ?.instance(instanceId)
        ?.context
        .artwork;
    return _RailSection(
      answers: answers,
      count: releases.length,
      title: strings.bookRailComingSoon,
      onRetry: (id) =>
          unawaited(ref.read(provider.notifier).reload(instanceId: id)),
      onSeeAll: () => unawaited(
        context.push<void>(calendarLocation(CalendarTab.agenda.name)),
      ),
      itemBuilder: (context, index, width) {
        final event = releases[index];
        final release = releaseKindLabel(strings, event.dateKind) ?? '';
        return PosterCard(
          key: ValueKey((event.itemRef, event.dateKind)),
          kind: MediaKind.book,
          images: event.images,
          artwork: artwork,
          title: event.title,
          width: width,
          reason: strings.movieDashReleaseOn(
            release,
            formatCompactWhen(context, event.date, now: now, withTime: false),
          ),
          chip: _chip(context, releaseState(event, today)),
          index: index,
          count: releases.length,
          onTap: () => openItem(context, ref, event.itemRef, event.title),
        );
      },
    );
  }
}

PosterChip _chip(BuildContext context, ItemState state) => PosterChip(
  icon: state.stateIcon,
  label: state.stateLabel(UiLocalizations.of(context)),
);

class _RailSection<T> extends StatelessWidget {
  const _RailSection({
    required this.answers,
    required this.count,
    required this.title,
    required this.onRetry,
    required this.onSeeAll,
    required this.itemBuilder,
  });

  final ServiceAnswers<T> answers;
  final int count;
  final String title;
  final void Function(String instanceId) onRetry;
  final VoidCallback onSeeAll;
  final PosterRailItem itemBuilder;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final unread = [
      for (final answer in answers)
        if (answer.value == null) answer,
    ];
    final stale = [
      for (final answer in answers)
        if (answer.value != null &&
            answer.failure != null &&
            answer.fetchedAt != null)
          answer,
    ];
    final readAt = stale.isEmpty
        ? null
        : stale
              .map((answer) => answer.fetchedAt!)
              .reduce((a, b) => a.isBefore(b) ? a : b);
    final notices = homeServiceStates(context, unread, onRetry: onRetry);
    if (count == 0 && notices.isEmpty && stale.isEmpty) {
      return const SliverToBoxAdapter();
    }
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          if (count > 0)
            PosterRail(
              title: title,
              itemCount: count,
              itemBuilder: itemBuilder,
              onSeeAll: onSeeAll,
              readAt: readAt,
              withReason: true,
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PosterRail.margin,
              ),
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
          ...notices,
          for (final answer in stale)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PosterRail.margin,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      failureMessage(context, answer.failure!),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  TextButton(
                    onPressed: () => onRetry(answer.instanceId),
                    child: Text(
                      UiLocalizations.of(context).retry,
                      semanticsLabel: strings.calendarRetryService(answer.name),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

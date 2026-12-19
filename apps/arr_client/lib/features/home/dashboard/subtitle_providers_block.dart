library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../../calendar/today.dart';
import '../home_section.dart';
import 'movie_stats_block.dart';
import 'subtitle_board_data.dart';

const _freshFor = Duration(minutes: 1);

class SubtitleProvidersBlock extends ConsumerWidget {
  const SubtitleProvidersBlock({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final provider = subtitleProvidersProvider(instanceId);
    final answers = ref.watch(provider);
    ref.watch(nowProvider);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final answer = answers.first;
    final counts = answer.value?.firstOrNull;
    final failure = answer.failure;
    final fetchedAt = answer.fetchedAt;
    final age = fetchedAt == null
        ? Duration.zero
        : ref.read(clockProvider)().difference(fetchedAt);
    void retry() =>
        unawaited(ref.read(provider.notifier).reload(instanceId: instanceId));
    final overview = ref
        .read(scopeProvider)
        ?.instance(instanceId)
        ?.capability(CapabilityKind.subtitle);
    void open() {
      if (overview is SubtitleOverview) {
        unawaited(context.push<void>(overview.providersRoute().location));
      }
    }

    return HomeSection(
      title: strings.subtitleProvidersHeading,
      children: [
        if (failure != null && counts == null)
          _Unread(failure: failure, onRetry: retry)
        else
          ...homeServiceStates(context, answers, onRetry: (_) => retry()),
        if (counts != null)
          _Counts(
            counts: counts,
            current: failure == null && age < _freshFor,
            onOpen: open,
          ),
        if (counts != null && failure == null && age >= _freshFor)
          HomeNote(strings.subtitleProvidersRead(_age(strings, age))),
      ],
    );
  }
}

String _age(AppLocalizations strings, Duration age) {
  if (age.inDays > 0) return strings.subtitleProvidersAgeDays(age.inDays);
  if (age.inHours > 0) return strings.subtitleProvidersAgeHours(age.inHours);
  return strings.subtitleProvidersAgeMinutes(age.inMinutes);
}

class _Unread extends StatelessWidget {
  const _Unread({required this.failure, required this.onRetry});

  final ServiceFailure failure;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: margin, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              strings.subtitleProvidersUnread(failureMessage(context, failure)),
              style: theme.textTheme.bodyMedium,
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: onRetry,
              child: Text(
                UiLocalizations.of(context).retry,
                semanticsLabel: strings.subtitleProvidersRetry,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Counts extends StatelessWidget {
  const _Counts({
    required this.counts,
    required this.current,
    required this.onOpen,
  });

  final SubtitleProviderCounts counts;

  final bool current;

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    if (counts.total == 0) {
      return CountGrid(
        tiles: [
          _Statement(
            state: ItemState.needsAttention,
            icon: Icons.warning_amber_outlined,
            text: current
                ? strings.subtitleProvidersNone
                : strings.subtitleProvidersNoneStale,
          ),
        ],
      );
    }
    if (current && !counts.hasTrouble && counts.unknown == 0) {
      return CountGrid(
        tiles: [
          _Statement(
            state: ItemState.downloaded,
            icon: Icons.check_circle_outline,
            text: strings.subtitleProvidersAllActive(counts.active),
            onTap: onOpen,
          ),
        ],
      );
    }
    return CountGrid(
      tiles: [
        if (counts.active > 0)
          _ProviderTile(
            kind: 'active',
            state: ItemState.downloaded,
            icon: Icons.check_circle_outline,
            label: strings.subtitleProvidersActive,
            count: counts.active,
            onTap: onOpen,
          ),
        if (counts.throttled > 0)
          _ProviderTile(
            kind: 'throttled',
            state: ItemState.needsAttention,
            icon: Icons.pause_circle_outline,
            label: strings.subtitleProvidersThrottled,
            count: counts.throttled,
            onTap: onOpen,
          ),
        if (counts.failing > 0)
          _ProviderTile(
            kind: 'failing',
            state: ItemState.missing,
            icon: Icons.error_outline,
            label: strings.subtitleProvidersFailing,
            count: counts.failing,
            onTap: onOpen,
          ),
        if (counts.unknown > 0)
          _ProviderTile(
            kind: 'unknown',
            state: ItemState.unmonitored,
            icon: Icons.help_outline,
            label: strings.subtitleProvidersUnknown,
            count: counts.unknown,
            onTap: onOpen,
          ),
      ],
    );
  }
}

class _ProviderTile extends StatelessWidget {
  const _ProviderTile({
    required this.kind,
    required this.state,
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
  });

  final String kind;
  final ItemState state;
  final IconData icon;
  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: strings.subtitleProvidersSpoken(count, kind),
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        key: ValueKey('providers-$kind'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: CountTile(state: state, icon: icon, label: label, count: count),
      ),
    );
  }
}

class _Statement extends StatelessWidget {
  const _Statement({
    required this.state,
    required this.icon,
    required this.text,
    this.onTap,
  });

  final ItemState state;
  final IconData icon;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tone = state.tone(context);
    final body = DecoratedBox(
      decoration: BoxDecoration(
        color: tone.container,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  icon,
                  size: MediaQuery.textScalerOf(context).scale(20),
                  color: tone.accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(text, style: TextStyle(color: tone.onContainer)),
              ),
            ],
          ),
        ),
      ),
    );
    return Semantics(
      button: onTap != null,
      label: text,
      excludeSemantics: true,
      onTap: onTap,
      child: onTap == null
          ? body
          : InkWell(
              key: const ValueKey('providers-all-active'),
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: body,
            ),
    );
  }
}

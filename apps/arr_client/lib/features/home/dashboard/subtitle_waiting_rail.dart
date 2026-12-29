library;

import 'dart:async';
import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../home_section.dart';
import 'subtitle_board_data.dart';

const waitingRailLimit = 12;

class SubtitleWaitingRail extends ConsumerWidget {
  const SubtitleWaitingRail({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final provider = subtitleWaitingProvider(instanceId);
    final answers = ref.watch(provider);
    final board = ref.watch(subtitleBoardProvider(instanceId))?.firstOrNull;
    final active = ref.watch(
      scopeProvider.select((scope) => scope?.instance(instanceId)),
    );
    final overview = active?.capability(CapabilityKind.subtitle);
    if (answers == null || answers.isEmpty || overview is! SubtitleOverview) {
      return const SliverToBoxAdapter();
    }
    final answer = answers.first;
    final read = answer.value?.firstOrNull;
    final entries = read?.entries;
    final partial = read?.partial ?? false;
    final partialLine = Padding(
      padding: EdgeInsets.symmetric(horizontal: pageMargin(context)),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(strings.subtitleWaitingPartial),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => unawaited(
              ref.read(provider.notifier).reload(instanceId: instanceId),
            ),
            child: Text(
              UiLocalizations.of(context).retry,
              semanticsLabel: strings.calendarRetryService(answer.name),
            ),
          ),
        ],
      ),
    );
    final summaryDown =
        board != null && board.value == null && board.failure != null;
    final notices = homeServiceStates(
      context,
      answers,
      onRetry: (id) =>
          unawaited(ref.read(provider.notifier).reload(instanceId: id)),
    );
    if (entries == null) {
      if (answer.failure != null && summaryDown) {
        return const SliverToBoxAdapter();
      }
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 16),
          child: answer.failure != null
              ? Column(children: notices)
              : Semantics(
                  label: UiLocalizations.of(context).loading,
                  child: const ExcludeSemantics(child: PosterRailSkeleton()),
                ),
        ),
      );
    }
    if (entries.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (partial) partialLine,
              if (answer.failure == null && !partial)
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: pageMargin(context),
                    vertical: 8,
                  ),
                  child: StateChip(
                    tone: ItemState.downloaded.tone(context),
                    icon: ItemState.downloaded.stateIcon,
                    text: strings.subtitleWaitingNone,
                  ),
                ),
              ...notices,
            ],
          ),
        ),
      );
    }
    final shown = entries.take(waitingRailLimit).toList();
    final artwork = active?.context.artwork;
    final chip = PosterChip(
      icon: ItemState.missing.stateIcon,
      label: strings.subtitleWaitingChip,
      color: ItemStateColors.dark.of(ItemState.missing).accent,
    );
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          PosterRail(
            title: strings.subtitleWaitingHeading,
            itemCount: shown.length,
            withReason: true,
            titleLines: 8,
            extraReasonLines: 1,
            itemBuilder: (context, index, width) {
              final item = shown[index];
              final movie = item.media.kind == SubtitleKind.movie;
              final languages = item.languages
                  .map(
                    (language) =>
                        serverText(language.name) ??
                        serverText(language.code) ??
                        '',
                  )
                  .where((name) => name.isNotEmpty)
                  .join(', ');
              final reason = movie
                  ? languages
                  : strings.subtitleWaitingReason(
                      item.atLeast
                          ? strings.subtitleWaitingEpisodesAtLeast(item.count)
                          : strings.subtitleWaitingEpisodes(item.count),
                      languages,
                    );
              return PosterCard(
                key: ValueKey(item.media),
                kind: movie ? MediaKind.movie : MediaKind.series,
                images: [?item.poster],
                artwork: artwork,
                title: serverText(item.title) ?? '',
                width: width,
                reason: reason,
                extraReasonLines: 1,
                chip: chip,
                index: index,
                count: shown.length,
                onTap: () => unawaited(
                  context.push<void>(overview.detailRoute(item.media).location),
                ),
              );
            },
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: math.max(0, pageMargin(context) - 12),
              ),
              child: TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () => unawaited(
                  context.push<void>(
                    overview.tabRoute(SubtitleEntryTab.wanted).location,
                  ),
                ),
                child: Semantics(
                  label: UiLocalizations.of(context)
                      .posterRailSeeAllOf(strings.subtitleWaitingHeading),
                  excludeSemantics: true,
                  child: Text(UiLocalizations.of(context).posterRailSeeAll),
                ),
              ),
            ),
          ),
          if (partial) partialLine,
          ...notices,
        ],
      ),
    );
  }
}

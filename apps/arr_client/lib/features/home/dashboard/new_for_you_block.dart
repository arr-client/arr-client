library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../../artwork/row_thumbnail.dart';
import '../../calendar/calendar_tiles.dart';
import '../../calendar/service_answer.dart';
import '../../calendar/today.dart';
import '../home_data.dart';
import '../home_section.dart';
import 'dashboard_card.dart';
import 'dashboard_logic.dart';

const _cardWidth = 128.0;

class NewForYouBlock extends ConsumerWidget {
  const NewForYouBlock({
    required this.instanceId,
    this.kind = MediaKind.series,
    this.title,
    super.key,
  });

  final String instanceId;
  final MediaKind kind;
  final String? title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final answers = ref.watch(recentlyAddedProvider)?.forInstance(instanceId);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final now = ref.read(clockProvider)();
    final imports = newForYou([
      for (final answer in answers) ...?answer.value,
    ], now);

    return HomeSection(
      title: title ?? strings.dashboardNewForYou,
      children: [
        ...homeServiceStates(
          context,
          withInterruptions(answers),
          onRetry: (id) => unawaited(
            ref.read(recentlyAddedProvider.notifier).reload(instanceId: id),
          ),
        ),
        if (imports.isNotEmpty)
          DashboardRail(
            children: [
              for (final (index, item) in imports.indexed)
                _NewCard(
                  key: ValueKey((index, item.importedAt, item.title)),
                  instanceId: instanceId,
                  kind: kind,
                  item: item,
                ),
            ],
          ),
        ...partialImportNotes(context, answers, [
          for (final answer in answers)
            ServiceAnswer(
              instanceId: answer.instanceId,
              name: answer.name,
              loading: answer.loading,
              value: imports,
            ),
        ]),
        if (imports.isEmpty && answers.anyRead)
          HomeNote(
            answers.allRead
                ? strings.dashboardNothingNew(newForYouDays)
                : strings.calendarNoImportsKnown,
          ),
      ],
    );
  }
}

class _NewCard extends ConsumerWidget {
  const _NewCard({
    required this.instanceId,
    required this.kind,
    required this.item,
    super.key,
  });

  final String instanceId;
  final MediaKind kind;
  final ImportedItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final spoken = strings.dashboardArrivedAt(
      formatDay(context, dayOf(item.importedAt)),
      formatTime(context, item.importedAt),
    );
    final itemRef = item.itemRef;
    return StateCard(
      tone: ItemState.downloaded.tone(context),
      width: _cardWidth,
      label: strings.dashboardCardLabel(
        item.title,
        spoken,
        ItemState.downloaded.stateLabel(UiLocalizations.of(context)),
      ),
      onTap: itemRef == null
          ? null
          : () => openItem(context, ref, itemRef, item.title),
      title: item.title,
      when: formatCompactWhen(
        context,
        item.importedAt,
        now: ref.read(clockProvider)(),
      ),
      thumbnail: kind == MediaKind.album
          ? CoverThumbnail(
              instanceId: instanceId,
              images: item.images,
              width: _cardWidth - StateAccent.barWidth,
            )
          : PosterThumbnail(
              instanceId: instanceId,
              kind: kind,
              images: item.images,
              title: item.title,
              width: _cardWidth - StateAccent.barWidth,
            ),
      badge: StateBadge.item(context, ItemState.downloaded, announce: false),
    );
  }
}

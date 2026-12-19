import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/calendar_tiles.dart';
import '../calendar/merge.dart';
import '../calendar/today.dart';
import 'home_data.dart';
import 'home_section.dart';

class RecentlyAddedSection extends ConsumerWidget {
  const RecentlyAddedSection({this.instanceId, super.key});

  final String? instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final answers = ref.watch(recentlyAddedProvider)?.forInstance(instanceId);
    if (answers == null || answers.isEmpty) return const SliverToBoxAdapter();
    final (capped, _) = capEachService<ImportedItem>(
      answers,
      (answer) => [
        for (final entry in importsNewestFirst([answer])) entry.item,
      ],
    );
    final imports = importsNewestFirst(capped);
    final days = [for (final entry in imports) dayOf(entry.item.importedAt)];

    final yesterday = addDays(today, -1);
    String heading(DateTime day) {
      final date = formatDay(context, day);
      if (!showRelativeDates(context)) return date;
      if (day == today) return strings.calendarTodayDate(date);
      if (day == yesterday) return strings.homeYesterdayDate(date);
      return date;
    }

    return HomeSection(
      title: strings.homeRecentlyAdded,
      children: [
        ...homeServiceStates(
          context,
          withInterruptions(answers),
          onRetry: (id) => unawaited(
            ref.read(recentlyAddedProvider.notifier).reload(instanceId: id),
          ),
        ),
        for (final (index, entry) in imports.indexed) ...[
          if (index == 0 || days[index - 1] != days[index])
            HomeSubheading(heading(days[index])),
          ImportTile(entry: entry, showService: answers.length > 1),
        ],
        ...partialImportNotes(context, answers, capped),
        if (imports.isEmpty && answers.anyRead)
          HomeNote(
            answers.allRead
                ? strings.homeNothingAdded
                : strings.calendarNoImportsKnown,
          ),
      ],
    );
  }
}

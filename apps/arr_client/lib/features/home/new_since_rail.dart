library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../library/library_tiles.dart' show libraryHeroTag;
import 'dashboard/music_rails.dart';
import 'home_data.dart';
import 'home_section.dart';
import 'new_since_data.dart';
import 'rails_data.dart';

String newSinceWhen(BuildContext context, DateTime since, DateTime now) {
  final strings = AppLocalizations.of(context);
  final word = sinceWordOf(since, now, relative: showRelativeDates(context));
  return switch (word) {
    SinceWord.morning => strings.homeSinceMorning,
    SinceWord.afternoon => strings.homeSinceAfternoon,
    SinceWord.evening => strings.homeSinceEvening,
    SinceWord.yesterday => strings.homeSinceYesterday,
    SinceWord.yesterdayEvening => strings.homeSinceYesterdayEvening,
    SinceWord.weekday => formatWeekday(context, since),
    SinceWord.date => formatMonthDay(context, since),
  };
}

class NewSinceRail extends ConsumerWidget {
  const NewSinceRail({
    required this.groups,
    required this.since,
    required this.now,
    required this.atLeast,
    required this.artworkOf,
    required this.onOpen,
    super.key,
  });

  final List<ImportGroup> groups;

  final DateTime since;

  final DateTime now;

  final bool atLeast;

  final ArtworkLoader? Function(String instanceId) artworkOf;

  final void Function(ItemRef target, String title) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (groups.isEmpty) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    final when = newSinceWhen(context, since, now);
    final count = groups.length;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: PosterRail(
        title: atLeast
            ? strings.homeNewSinceCountMore(when, count)
            : strings.homeNewSinceCount(when, count),
        spokenTitle: atLeast
            ? strings.homeNewSinceSpokenMore(when)
            : strings.homeNewSinceSpoken(when),
        titleLines: newSinceHeadingLines,
        itemCount: count,
        withReason: true,
        extraReasonLines: 1,
        itemBuilder: (context, index, width) {
          final group = groups[index];
          final entry = group.latest;
          final item = entry.value;
          final target = group.target;
          final arrived = formatCompactWhen(
            context,
            item.importedAt,
            now: now,
            withTime: false,
          );
          return PosterCard(
            key: ValueKey((entry.instanceId, group.target, group.title)),
            kind: group.kind ?? MediaKind.series,
            images: item.images,
            artwork: artworkOf(entry.instanceId),
            title: group.title,
            width: width,
            extraReasonLines: 1,
            reason: !group.several
                ? arrived
                : group.atLeast
                ? strings.homeAddedEpisodesAtLeast(group.count)
                : strings.homeAddedEpisodes(group.count),
            spokenReason: !group.several
                ? null
                : group.atLeast
                ? strings.homeAddedEpisodesAtLeastSpoken(group.count, arrived)
                : strings.homeAddedEpisodesSpoken(group.count, arrived),
            chip: _chip(context),
            index: index,
            count: count,
            onTap: target == null
                ? null
                : () => onOpen(target, group.openTitle),
            heroTag: target == null ? null : libraryHeroTag(target),
          );
        },
      ),
    );
  }
}

PosterChip? _chip(BuildContext context) {
  final shown = posterStateOf(ItemState.downloaded);
  return shown == null ? null : albumChip(context, shown);
}

class NewSinceWatcher extends ConsumerStatefulWidget {
  const NewSinceWatcher({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<NewSinceWatcher> createState() => _NewSinceWatcherState();
}

class _NewSinceWatcherState extends ConsumerState<NewSinceWatcher>
    with WidgetsBindingObserver {
  Timer? _timer;
  var _visible = false;
  var _first = true;
  var _dwelled = false;
  AppLifecycleState? _life = SchedulerBinding.instance.lifecycleState;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref
      ..listenManual(recentlyAddedProvider, (_, _) => _settle())
      ..listenManual(newSinceProvider, (_, _) => _settle());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _life = state;
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    final visible =
        TickerMode.valuesOf(context).enabled &&
        (_life == null || _life == AppLifecycleState.resumed);
    if (visible == _visible) return;
    _visible = visible;
    _timer?.cancel();
    _dwelled = false;
    if (!visible) return;
    if (!_first) {
      scheduleMicrotask(() {
        if (mounted) ref.read(newSinceProvider.notifier).returned();
      });
    }
    _first = false;
    _timer = Timer(newSinceDwell, () {
      _dwelled = true;
      _settle();
    });
  }

  void _settle() {
    if (!_dwelled) return;
    final added = ref.read(recentlyAddedProvider);
    unawaited(
      ref
          .read(newSinceProvider.notifier)
          .settle(added == null ? null : withInterruptions(added)),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

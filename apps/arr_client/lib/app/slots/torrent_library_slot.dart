library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../features/activity/queue/queue_controller.dart';
import '../../features/activity/queue/queue_labels.dart';
import '../../features/activity/queue/queue_leading.dart';
import '../../features/activity/queue/visible_watch.dart';
import '../../features/search/add/open_item.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../providers.dart';

const torrentLibraryListed = 5;

Widget buildTorrentLibrary(
  BuildContext context,
  TorrentLibraryBuilder builder,
) => TorrentLibraryReader(builder: builder);

class TorrentLibraryReader extends ConsumerWidget {
  const TorrentLibraryReader({required this.builder, super.key});

  final TorrentLibraryBuilder builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(scopeProvider);
    if (scope == null || scope.providers(CapabilityKind.queue).isEmpty) {
      return builder(context, const NoTorrentLibrary());
    }
    return VisibleWatch(
      watch: (ref) => ref.read(queueProvider.notifier).watch(),
      child: _Reading(builder: builder),
    );
  }
}

class _Reading extends ConsumerWidget {
  const _Reading({required this.builder});

  final TorrentLibraryBuilder builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      builder(context, QueueTorrentLibrary(ref.watch(queueProvider).queues));
}

typedef _Match = (InstanceQueue, QueueItem);

final class QueueTorrentLibrary implements TorrentLibrary {
  QueueTorrentLibrary(this.queues) {
    for (final queue in queues) {
      if (!_read(queue)) continue;
      for (final item in queue.items!) {
        final id = item.downloadId?.toLowerCase();
        if (id == null || id.isEmpty) continue;
        (_byHash[id] ??= []).add((queue, item));
      }
    }
  }

  final List<InstanceQueue> queues;

  final _byHash = <String, List<_Match>>{};

  static bool _read(InstanceQueue queue) =>
      queue.items != null && queue.failure == null && !queue.outdated;

  @override
  bool get configured => queues.isNotEmpty;

  @override
  bool get complete => queues.isNotEmpty && queues.every(_read);

  @override
  bool get failed => queues.any((queue) => queue.failure != null);

  List<_Match> _matches(Iterable<String> hashes) {
    final found = <_Match>[];
    for (final hash in hashes) {
      for (final match in _byHash[hash.toLowerCase()] ?? const <_Match>[]) {
        if (!found.contains(match)) found.add(match);
      }
    }
    return found;
  }

  @override
  bool? inQueue(Iterable<String> hashes) {
    if (_matches(hashes).isNotEmpty) return true;
    return complete ? false : null;
  }

  @override
  Widget? line(BuildContext context, Iterable<String> hashes) {
    final matches = _matches(hashes);
    if (matches.isEmpty) return null;
    return TorrentForLine(matches: matches, showService: queues.length > 1);
  }
}

class TorrentForLine extends StatelessWidget {
  const TorrentForLine({
    required this.matches,
    required this.showService,
    super.key,
  });

  final List<(InstanceQueue, QueueItem)> matches;

  final bool showService;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final shown = matches.take(torrentLibraryListed).toList();
    final hidden = matches.length - shown.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (matches.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Semantics(
              header: true,
              child: Text(
                strings.torrentForMany(matches.length),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ),
        for (final (queue, item) in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: _ForEntry(
              queue: queue,
              item: item,
              showService: showService,
            ),
          ),
        if (hidden > 0) Text(strings.torrentForMore(hidden)),
      ],
    );
  }
}

class _ForEntry extends StatelessWidget {
  const _ForEntry({
    required this.queue,
    required this.item,
    required this.showService,
  });

  final InstanceQueue queue;

  final QueueItem item;

  final bool showService;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final state = queueItemState(item);
    final name = queueName(strings, item);
    final text = switch (item.episode) {
      final episode? => strings.torrentForEpisode(
        switch (item.details?.seriesTitle) {
          final series? when series.isNotEmpty => series,
          _ => queueTitle(strings, item),
        },
        _numbering(context, strings, episode),
      ),
      null => strings.torrentForOne(name),
    };
    final word = queueHeadline(strings, item);
    final service = showService
        ? strings.torrentForService(word, queue.instance.instance.name)
        : word;
    final target = item.itemRef ?? item.parent;
    final location = target == null
        ? null
        : itemLocation(queue.instance, target, name);
    final open = location == null
        ? null
        : () => unawaited(context.push<void>(location));
    return Semantics(
      container: true,
      button: open != null,
      onTap: open,
      onTapHint: open == null ? null : strings.torrentForOpen,
      label: strings.torrentForLabel(service, text),
      child: ExcludeSemantics(
        child: StateAccent(
          state: state,
          child: ListTile(
            tileColor: StateAccent.tint(context, state),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            leading: queueLeading(
              context,
              instanceId: queue.instance.instance.id,
              item: item,
              images: queueImages(item) ?? const [],
              name: name,
            ),
            title: Text(text),
            subtitle: Text(service),
            onTap: open,
          ),
        ),
      ),
    );
  }

  static String _numbering(
    BuildContext context,
    AppLocalizations strings,
    QueueEpisode episode,
  ) {
    final code = strings.wantedEpisodeNumber(
      '${episode.seasonNumber}'.padLeft(2, '0'),
      '${episode.episodeNumber}'.padLeft(2, '0'),
    );
    return queueEpisodeNumbering(context, episode, code) ?? code;
  }
}

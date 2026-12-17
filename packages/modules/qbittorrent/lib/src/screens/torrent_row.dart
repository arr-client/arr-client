library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/qbittorrent_localizations.dart';
import '../models/torrent.dart';
import 'torrent_look.dart';

class TorrentRow extends StatelessWidget {
  const TorrentRow(this.torrent, {this.onTap, this.forLine, super.key});

  final Torrent torrent;

  final VoidCallback? onTap;

  final Widget? forLine;

  @override
  Widget build(BuildContext context) {
    final strings = QbittorrentLocalizations.of(context);
    final theme = Theme.of(context);
    final look = lookOf(context, strings, torrent);
    final tone = look.tone;
    final name = serverText(torrent.name) ?? strings.torrentUntitled;
    final percent = (torrent.progress * 100).floor();
    final eta = torrent.timeLeft;
    final added = torrent.addedOn;
    final facts = <(IconData, String)>[
      (Icons.straighten, formatBytes(context, torrent.size)),
      if (torrent.downSpeed > 0)
        (
          Icons.south,
          strings.torrentFactDown(formatSpeed(context, torrent.downSpeed)),
        ),
      if (torrent.upSpeed > 0)
        (
          Icons.north,
          strings.torrentFactUp(formatSpeed(context, torrent.upSpeed)),
        ),
      if (eta != null)
        (Icons.schedule, strings.torrentFactEta(formatDuration(context, eta))),
      (
        Icons.balance,
        torrent.ratio < 0
            ? strings.torrentFactRatioAbove
            : strings.torrentFactRatio(torrent.ratio.toStringAsFixed(2)),
      ),
      if (torrent.seeds > 0 || torrent.peers > 0)
        (
          Icons.group_outlined,
          strings.torrentFactPeers(torrent.seeds, torrent.peers),
        ),
      if (added != null)
        (
          Icons.event,
          strings.torrentFactAdded(formatDay(context, added.toLocal())),
        ),
      if (serverText(torrent.category) case final category?)
        (Icons.folder_outlined, strings.torrentFactCategory(category)),
      for (final tag in torrent.tags)
        if (serverText(tag) case final text?)
          (Icons.sell_outlined, strings.torrentFactTag(text)),
    ];
    final reason = serverText(torrent.error);
    final spoken = [
      strings.torrentPercent(percent),
      for (final fact in facts) fact.$2,
      if (reason != null) strings.torrentErrorReason(reason),
    ].join(', ');
    final onTone = theme.textTheme.bodyMedium?.copyWith(
      color: tone.onContainer,
    );
    return Material(
      color: tone.container,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: StateAccent.toned(
        tone: tone,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              container: true,
              button: onTap != null,
              onTap: onTap,
              onTapHint: onTap == null ? null : strings.torrentRowOpen,
              label: strings.torrentRowLabel(look.word, name, spoken),
              child: ExcludeSemantics(
                child: InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: StateAccent.barWidth + 12,
                      end: 12,
                      top: 12,
                      bottom: 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            StateBadge(
                              tone: tone,
                              icon: look.icon,
                              word: look.word,
                              announce: false,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(color: tone.onContainer),
                                  ),
                                  Text(
                                    look.word,
                                    style: onTone?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: LinearProgressIndicator(
                                  value: torrent.progress,
                                  minHeight: 8,
                                  borderRadius: BorderRadius.circular(4),
                                  color: tone.accent,
                                  backgroundColor: tone.onContainer.withValues(
                                    alpha: 0.25,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                strings.torrentPercent(percent),
                                style: onTone,
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            children: [
                              for (final (icon, text) in facts)
                                _Fact(icon: icon, text: text, tone: tone),
                            ],
                          ),
                        ),
                        if (reason != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              strings.torrentErrorReason(reason),
                              style: onTone,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (forLine case final line?)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: StateAccent.barWidth + 12,
                  end: 12,
                  bottom: 12,
                ),
                child: line,
              ),
          ],
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text, required this.tone});

  final IconData icon;

  final String text;

  final StateTone tone;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(
        icon,
        size: MediaQuery.textScalerOf(context).scale(16),
        color: tone.accent,
      ),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: tone.onContainer),
        ),
      ),
    ],
  );
}

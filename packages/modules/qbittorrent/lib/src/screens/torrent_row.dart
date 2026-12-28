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
    final coming =
        eta != null &&
        (torrent.state == TorrentState.downloading ||
            torrent.state == TorrentState.metadata);
    final glance = coming
        ? strings.torrentReadyIn(formatDuration(context, eta))
        : look.word;
    final reason = serverText(torrent.error);
    final spoken = [
      strings.torrentPercent(percent),
      if (coming) glance,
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
                              child: Text(
                                name,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: tone.onContainer,
                                ),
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
                          child: Text(
                            glance,
                            style: onTone?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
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

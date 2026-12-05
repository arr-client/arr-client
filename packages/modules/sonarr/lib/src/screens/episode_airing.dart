library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';
import 'series_header_parts.dart';

String airingSentence(
  SonarrLocalizations strings, {
  required DateTime aired,
  required DateTime now,
  required String time,
  String? absolute,
}) {
  final relative = absolute ?? relativeText(strings, aired, now);
  return aired.isAfter(now)
      ? strings.episodeAirs(relative, time)
      : strings.episodeAired(relative);
}

List<String> episodeAiringLines(
  BuildContext context,
  SonarrLocalizations strings,
  Episode episode, {
  required DateTime now,
}) {
  final aired = episode.airDateUtc;
  final daily =
      episode.seriesType == SeriesType.daily && episode.airDay != null;
  return [
    if (aired != null) ...[
      airingSentence(
        strings,
        aired: aired,
        now: now,
        time: formatTime(context, aired),
        absolute: showRelativeDates(context) ? null : formatDay(context, aired),
      ),
      if (!daily)
        strings.airs(
          strings.dateAndTime(
            formatDay(context, aired),
            formatTime(context, aired),
          ),
        ),
    ],
    ?(episode.network == null
        ? null
        : strings.episodeNetwork(episode.network!)),
    ?(episode.runtime == null
        ? null
        : strings.rowRuntime(episode.runtime!.inMinutes)),
  ];
}

class EpisodeAiring extends StatelessWidget {
  const EpisodeAiring({required this.episode, super.key});

  final Episode episode;

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    final lines = episodeAiringLines(
      context,
      strings,
      episode,
      now: DateTime.now(),
    );
    if (lines.isEmpty) return const SizedBox.shrink();
    return Semantics(
      container: true,
      label: lines.join(strings.listSeparator),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(lines.first, style: Theme.of(context).textTheme.titleMedium),
          for (final line in lines.skip(1)) Text(line),
        ],
      ),
    );
  }
}

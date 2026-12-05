import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';

ItemState seasonState(Season season, {bool downloading = false}) {
  final wanted = season.episodeCount;
  return ItemState.resolve(
    downloading: downloading,
    allWantedPresent: wanted > 0 && season.episodeFileCount >= wanted,
    anyPresent: season.episodeFileCount > 0,
    monitored: season.monitored,
    released: wanted > 0,
  );
}

class SeasonProgress extends StatelessWidget {
  const SeasonProgress({
    required this.season,
    this.downloading = false,
    super.key,
  });

  final bool downloading;

  final Season season;

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    final wanted = season.episodeCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          wanted > 0
              ? strings.episodeProgress(season.episodeFileCount, wanted)
              : strings.episodeTotal(season.totalEpisodeCount),
        ),
        if (wanted > 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: ExcludeSemantics(
              child: LinearProgressIndicator(
                color: seasonState(
                  season,
                  downloading: downloading,
                ).tone(context).accent,
                value: (season.episodeFileCount / wanted).clamp(0, 1),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: ItemStateLine(seasonState(season, downloading: downloading)),
        ),
        if (!season.monitored) Text(UiLocalizations.of(context).notMonitored),
      ],
    );
  }
}

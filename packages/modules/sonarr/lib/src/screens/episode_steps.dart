library;

import 'package:core/core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/sonarr_localizations.dart';
import '../sonarr_routes.dart';
import 'labels.dart';

typedef EpisodeNeighbours = ({Episode? previous, Episode? next});

EpisodeNeighbours episodeNeighbours(List<Episode> episodes, Episode current) {
  final season = [
    for (final episode in episodes)
      if (episode.seasonNumber == current.seasonNumber) episode,
  ]..sort((a, b) => a.episodeNumber.compareTo(b.episodeNumber));
  final index = season.indexWhere((episode) => episode.ref == current.ref);
  if (index < 0) return (previous: null, next: null);
  return (
    previous: index > 0 ? season[index - 1] : null,
    next: index < season.length - 1 ? season[index + 1] : null,
  );
}

class EpisodeSteps extends StatelessWidget {
  const EpisodeSteps({required this.neighbours, super.key});

  final EpisodeNeighbours neighbours;

  @override
  Widget build(BuildContext context) {
    final previous = neighbours.previous;
    final next = neighbours.next;
    if (previous == null && next == null) return const SizedBox.shrink();
    final strings = SonarrLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (previous != null)
            StepButton(
              icon: Icons.chevron_left,
              text: strings.previousEpisode,
              spoken: strings.previousEpisodeTo(
                _name(context, strings, previous),
              ),
              target: previous.ref,
            ),
          if (next != null)
            StepButton(
              icon: Icons.chevron_right,
              text: strings.nextEpisode,
              spoken: strings.nextEpisodeTo(_name(context, strings, next)),
              target: next.ref,
              trailing: true,
            ),
        ],
      ),
    );
  }

  String _name(
    BuildContext context,
    SonarrLocalizations strings,
    Episode episode,
  ) => strings.numberedEpisode(
    episode.episodeNumber,
    episodeTitle(strings, episode),
  );
}

class StepButton extends StatelessWidget {
  const StepButton({
    required this.icon,
    required this.text,
    required this.spoken,
    required this.target,
    this.trailing = false,
    super.key,
  });

  final IconData icon;

  final String text;

  final String spoken;

  final ItemRef target;

  final bool trailing;

  @override
  Widget build(BuildContext context) {
    final style = OutlinedButton.styleFrom(minimumSize: const Size(48, 48));
    void open() => context.pushReplacement(itemRoute(target).location);
    return Semantics(
      container: true,
      button: true,
      label: spoken,
      excludeSemantics: true,
      onTap: open,
      child: trailing
          ? OutlinedButton(
              style: style,
              onPressed: open,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: Text(text)),
                  Icon(icon),
                ],
              ),
            )
          : OutlinedButton(
              style: style,
              onPressed: open,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon),
                  Flexible(child: Text(text)),
                ],
              ),
            ),
    );
  }
}

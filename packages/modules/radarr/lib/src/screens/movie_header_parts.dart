import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/radarr_localizations.dart';
import 'movie_links.dart';

const _target = 48.0;

typedef MovieStatusLook = ({
  String label,
  String meaning,
  IconData icon,
  StateTone tone,
});

MovieStatusLook? movieStatusLook(
  BuildContext context,
  RadarrLocalizations strings,
  MovieStatus status,
) {
  final colors = ItemStateColors.ofContext(context);
  return switch (status) {
    MovieStatus.tba => (
      label: strings.movieStatusTba,
      meaning: strings.movieStatusMeaningTba,
      icon: Icons.hourglass_empty,
      tone: colors.unreleased,
    ),
    MovieStatus.announced => (
      label: strings.movieStatusAnnounced,
      meaning: strings.movieStatusMeaningAnnounced,
      icon: Icons.campaign_outlined,
      tone: colors.unreleased,
    ),
    MovieStatus.inCinemas => (
      label: strings.movieStatusInCinemas,
      meaning: strings.movieStatusMeaningInCinemas,
      icon: Icons.theaters_outlined,
      tone: colors.onAir,
    ),
    MovieStatus.released => (
      label: strings.movieStatusReleased,
      meaning: strings.movieStatusMeaningReleased,
      icon: Icons.event_available_outlined,
      tone: colors.unmonitored,
    ),
    MovieStatus.deleted => (
      label: strings.movieStatusDeleted,
      meaning: strings.movieStatusMeaningDeleted,
      icon: Icons.delete_outline,
      tone: colors.missing,
    ),
    MovieStatus.unknown => null,
  };
}

String? minimumAvailabilityLabel(
  RadarrLocalizations strings,
  MinimumAvailability availability,
) => switch (availability) {
  MinimumAvailability.tba => strings.movieStatusTba,
  MinimumAvailability.announced => strings.movieStatusAnnounced,
  MinimumAvailability.inCinemas => strings.movieStatusInCinemas,
  MinimumAvailability.released => strings.movieStatusReleased,
  MinimumAvailability.unknown => null,
};

class MovieStatusChip extends StatelessWidget {
  const MovieStatusChip(this.status, {super.key});

  final MovieStatus status;

  @override
  Widget build(BuildContext context) {
    final strings = RadarrLocalizations.of(context);
    final look = movieStatusLook(context, strings, status);
    if (look == null) return const SizedBox.shrink();
    void explain() => unawaited(
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: Icon(look.icon, color: look.tone.accent),
          title: Text(look.label),
          content: Text(look.meaning),
          actions: [
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(_target, _target),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(RadarrLocalizations.of(context).movieCloseSheet),
            ),
          ],
        ),
      ),
    );
    return Semantics(
      button: true,
      label: strings.movieStatusChipLabel(look.label),
      excludeSemantics: true,
      onTap: explain,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: explain,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: _target,
            minWidth: _target,
          ),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: 1,
            child: StateChip(
              tone: look.tone,
              icon: look.icon,
              text: look.label,
            ),
          ),
        ),
      ),
    );
  }
}

String movieLinkName(RadarrLocalizations strings, MovieLinkSite site) =>
    switch (site) {
      MovieLinkSite.tmdb => strings.movieLinkTmdb,
      MovieLinkSite.imdb => strings.movieLinkImdb,
      MovieLinkSite.trakt => strings.movieLinkTrakt,
      MovieLinkSite.trailer => strings.movieLinkTrailer,
    };

class MovieLinks extends StatelessWidget {
  const MovieLinks(this.links, {super.key});

  final List<MovieLink> links;

  @override
  Widget build(BuildContext context) {
    if (links.isEmpty) return const SizedBox.shrink();
    final strings = RadarrLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            strings.movieLinksTitle,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [for (final link in links) _LinkButton(link)],
        ),
      ],
    );
  }
}

class _LinkButton extends StatelessWidget {
  const _LinkButton(this.link);

  final MovieLink link;

  @override
  Widget build(BuildContext context) {
    final strings = RadarrLocalizations.of(context);
    final name = movieLinkName(strings, link.site);
    final trailer = link.site == MovieLinkSite.trailer;
    void open() => unawaited(
      openExternalPage(
        context,
        link.url,
        failedMessage: strings.movieLinkFailed('${link.url}'),
      ),
    );
    return Semantics(
      button: true,
      label: trailer ? strings.movieTrailerOpen : strings.movieLinkOpen(name),
      excludeSemantics: true,
      onTap: open,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(_target, _target),
        ),
        onPressed: open,
        icon: Icon(trailer ? Icons.play_circle_outline : Icons.open_in_new),
        label: Text(name),
      ),
    );
  }
}

class MovieAlternateTitlesButton extends StatelessWidget {
  const MovieAlternateTitlesButton(this.titles, {super.key});

  final List<AlternateTitle> titles;

  @override
  Widget build(BuildContext context) {
    if (titles.isEmpty) return const SizedBox.shrink();
    final strings = RadarrLocalizations.of(context);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        style: TextButton.styleFrom(minimumSize: const Size(_target, _target)),
        onPressed: () => unawaited(
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            showDragHandle: true,
            useSafeArea: true,
            builder: (context) => _AlternateTitlesSheet(titles),
          ),
        ),
        icon: const Icon(Icons.translate),
        label: Text(strings.movieAlternateTitlesButton(titles.length)),
      ),
    );
  }
}

class _AlternateTitlesSheet extends StatelessWidget {
  const _AlternateTitlesSheet(this.titles);

  final List<AlternateTitle> titles;

  @override
  Widget build(BuildContext context) {
    final strings = RadarrLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Semantics(
            header: true,
            child: Text(
              strings.movieAlternateTitles,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final title in titles) ListTile(title: Text(title.title)),
            ],
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(_target, _target),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(strings.movieCloseSheet),
            ),
          ),
        ),
      ],
    );
  }
}

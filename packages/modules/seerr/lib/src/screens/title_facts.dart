library;

import 'dart:async';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/facts.dart';
import '../l10n/generated/seerr_localizations.dart';
import 'title_parts.dart';

const _target = 48.0;

const _collapsedLines = 4;

const bannerLift = 40.0;

final titleClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

int _daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

class TitleBackdrop extends StatelessWidget {
  const TitleBackdrop({required this.source, super.key});

  final ImageProvider<Object> source;

  static const _maxHeight = 200.0;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(color: colors.surfaceContainerHighest);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final image = ResizeImage(
          source,
          width: (width * MediaQuery.devicePixelRatioOf(context)).ceil(),
          policy: ResizeImagePolicy.fit,
        );
        return ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: min(width * 9 / 16, _maxHeight),
              width: width,
              child: Image(
                image: image,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                excludeFromSemantics: true,
                gaplessPlayback: true,
                frameBuilder: (context, child, frame, wasSynchronouslyLoaded) =>
                    frame == null && !wasSynchronouslyLoaded
                    ? placeholder
                    : child,
                errorBuilder: (context, error, stackTrace) {
                  unawaited(image.evict());
                  return placeholder;
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

class RaisedPoster extends StatelessWidget {
  const RaisedPoster({
    required this.title,
    required this.artwork,
    required this.width,
    super.key,
  });

  final DiscoveryTitle title;

  final ArtworkLoader artwork;

  final double width;

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: const Offset(0, -bannerLift),
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: Theme.of(context).colorScheme.surface,
          width: 2,
        ),
      ),
      child: TitlePoster(title: title, artwork: artwork, width: width),
    ),
  );
}

class TitleFactsBlock extends StatelessWidget {
  const TitleFactsBlock({
    required this.facts,
    required this.type,
    this.today,
    this.onOpen,
    super.key,
  });

  final TitleFacts facts;

  final DiscoveryMediaType type;

  final void Function(DiscoveryFacet facet)? onOpen;

  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final tagline = facts.tagline;
    final runtime = _runtime(strings, facts, type);
    final release = _release(context, strings, facts, today ?? DateTime.now());
    final overview = facts.overview;
    Widget facetGroup(String heading, List<DiscoveryFacet> facets) {
      if (facets.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Semantics(
          container: true,
          label: heading,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final facet in facets)
                if (serverText(facet.name) case final name?)
                  onOpen == null
                      ? Chip(
                          label: Text(name),
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        )
                      : _FacetChip(
                          name: name,
                          tooltip: strings.facetOpen(name),
                          onPressed: () => onOpen!(facet),
                        ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (tagline != null) ...[
          const SizedBox(height: 12),
          Text(
            tagline,
            style: theme.textTheme.titleSmall?.copyWith(
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
        facetGroup(strings.genresHeading, facts.genres),
        facetGroup(strings.studiosHeading, facts.studios),
        facetGroup(strings.networksHeading, facts.networks),
        if (runtime != null) IconLine(Icons.schedule, runtime),
        if (release != null) IconLine(release.$1, release.$2),
        if (overview != null) ...[
          const SizedBox(height: 16),
          Semantics(
            container: true,
            header: true,
            child: Text(
              strings.synopsisHeading,
              style: theme.textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 4),
          Synopsis(overview),
        ],
        if (facts.videos.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [for (final video in facts.videos) _VideoButton(video)],
          ),
        ],
      ],
    );
  }
}

class _FacetChip extends StatelessWidget {
  const _FacetChip({
    required this.name,
    required this.tooltip,
    required this.onPressed,
  });

  final String name;

  final String tooltip;

  final VoidCallback onPressed;

  static const _padding = 8.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => ActionChip(
      padding: const EdgeInsets.all(_padding),
      labelPadding: const EdgeInsets.symmetric(horizontal: _padding),
      tooltip: tooltip,
      onPressed: onPressed,
      label: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: max(0, constraints.maxWidth - 4 * _padding),
        ),
        child: Builder(
          builder: (context) => DefaultTextStyle(
            style: DefaultTextStyle.of(context).style,
            child: Text(name),
          ),
        ),
      ),
    ),
  );
}

String? _runtime(
  SeerrLocalizations strings,
  TitleFacts facts,
  DiscoveryMediaType type,
) {
  final minutes = facts.runtimeMinutes;
  if (minutes == null) return null;
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  final time = hours == 0
      ? strings.runtimeMinutes(rest)
      : rest == 0
      ? strings.runtimeHours(hours)
      : strings.runtimeHoursMinutes(hours, rest);
  return type == DiscoveryMediaType.series
      ? strings.runtimeEpisode(time)
      : time;
}

(IconData, String)? _release(
  BuildContext context,
  SeerrLocalizations strings,
  TitleFacts facts,
  DateTime now,
) {
  final date = facts.releaseDate;
  final today = DateTime(now.year, now.month, now.day);
  final ahead = date != null && date.isAfter(today);
  (IconData, String) upcoming(DateTime day) => (
    Icons.event,
    strings.releaseUpcoming(
      formatShortDay(context, day),
      strings.releaseCountdown(_daysBetween(today, day)),
    ),
  );
  switch (facts.status) {
    case TitleStatus.cancelled:
      return (Icons.block, strings.releaseCancelled);
    case TitleStatus.ended:
      return (Icons.event_busy, strings.releaseEnded);
    case TitleStatus.inProduction:
      return (Icons.construction, strings.releaseInProduction);
    case TitleStatus.airing:
      if (ahead) return upcoming(date);
      return (
        Icons.live_tv,
        date == null
            ? strings.releaseAiring
            : strings.releaseAiringSince(formatShortDay(context, date)),
      );
    case TitleStatus.released:
      return (
        Icons.event_available,
        date == null
            ? strings.releaseReleasedNoDate
            : strings.releaseReleased(formatShortDay(context, date)),
      );
    case TitleStatus.planned:
      if (ahead) return upcoming(date);
      return date == null
          ? (Icons.event, strings.releasePlanned)
          : (
              Icons.event_available,
              strings.releaseReleased(formatShortDay(context, date)),
            );
    case TitleStatus.unknown:
      if (date == null) return null;
      if (ahead) return upcoming(date);
      return (
        Icons.event_available,
        strings.releaseReleased(formatShortDay(context, date)),
      );
  }
}

class Synopsis extends StatefulWidget {
  const Synopsis(this.text, {super.key});

  final String text;

  @override
  State<Synopsis> createState() => _SynopsisState();
}

class _SynopsisState extends State<Synopsis> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final style = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          textDirection: direction,
          textScaler: scaler,
          maxLines: _collapsedLines,
        )..layout(maxWidth: constraints.maxWidth);
        final long = painter.didExceedMaxLines;
        painter.dispose();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.text,
              maxLines: long && !_open ? _collapsedLines : null,
              overflow: long && !_open ? TextOverflow.ellipsis : null,
            ),
            if (long)
              Semantics(
                expanded: _open,
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(_target, _target),
                  ),
                  onPressed: () => setState(() => _open = !_open),
                  child: Text(
                    _open ? strings.synopsisShowLess : strings.synopsisShowMore,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _VideoButton extends StatelessWidget {
  const _VideoButton(this.video);

  final TitleVideo video;

  Future<void> _open(BuildContext context, String label) async {
    final strings = SeerrLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: strings.videoAskTitle,
      target: label,
      consequence: strings.videoAskConsequence,
      confirmLabel: strings.videoAskOpen,
      destructive: false,
    );
    if (!confirmed || !context.mounted) return;
    await openExternalPage(
      context,
      video.url,
      failedMessage: strings.videoFailed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final label = switch (video.kind) {
      VideoKind.trailer => strings.videoTrailer,
      VideoKind.teaser => strings.videoTeaser,
    };
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(_target, _target),
      ),
      onPressed: () => unawaited(_open(context, label)),
      icon: const Icon(Icons.play_circle_outline),
      label: Text(label),
    );
  }
}

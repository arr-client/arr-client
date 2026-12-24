library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';
import 'labels.dart';
import 'series_facts.dart';
import 'sonarr_actions.dart';
import 'sonarr_actions_controller.dart';
import 'sonarr_sources.dart';

const _target = 48.0;

enum SeriesPrimary { search, downloading, airsTonight, available, unreleased }

SeriesPrimary? seriesPrimaryOf(
  Series series, {
  required bool canSearch,
  required DateTime now,
}) {
  final next = series.nextAiring?.toLocal();
  final tonight =
      next != null &&
      next.isAfter(now) &&
      next.year == now.year &&
      next.month == now.month &&
      next.day == now.day;
  return switch (series.state) {
    ItemState.downloading => SeriesPrimary.downloading,
    ItemState.downloaded when tonight => SeriesPrimary.airsTonight,
    ItemState.unreleased when tonight => SeriesPrimary.airsTonight,
    ItemState.downloaded => SeriesPrimary.available,
    ItemState.unreleased => SeriesPrimary.unreleased,
    ItemState.needsAttention ||
    ItemState.partial ||
    ItemState.unmonitored ||
    ItemState.missing => canSearch ? SeriesPrimary.search : null,
  };
}

MediaImage? _firstOf(List<MediaImage> images, List<MediaImageType> types) =>
    [for (final type in types) ...images.where((image) => image.type == type)]
        .firstOrNull;

class SeriesHeader extends ConsumerWidget {
  const SeriesHeader({
    required this.sources,
    required this.series,
    required this.news,
    required this.isStale,
    super.key,
  });

  final SonarrSources sources;
  final Series series;
  final SeriesNews? news;
  final bool isStale;

  static bool offersSearch(
    SonarrSources sources,
    Series series, {
    required DateTime now,
  }) =>
      seriesPrimaryOf(
        series,
        canSearch: sources.commands.supports(
          CommandAction.search,
          MediaTarget(series.ref),
        ),
        now: now,
      ) ==
      SeriesPrimary.search;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SonarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final target = MediaTarget(series.ref);
    final key = (sources, target);
    final now = DateTime.now();
    final primary = seriesPrimaryOf(
      series,
      canSearch: sources.commands.supports(CommandAction.search, target),
      now: now,
    );
    final searching = primary == SeriesPrimary.search
        ? ref.watch(
            sonarrActionsProvider(key)
                .select((state) => state.commands[CommandAction.search]?.busy),
          )
        : null;
    final years = runningYears(series);
    final yearsText = switch (years) {
      (:final start, :final end?, open: _) => strings.yearsRange(
        '$start',
        '$end',
      ),
      (:final start, end: null, open: true) => strings.yearsOpen('$start'),
      (:final start, end: null, open: false) => '$start',
      null => null,
    };
    final runtime = series.runtime;
    final facts = [
      ?yearsText,
      ?series.network,
      if (runtime != null) strings.minutes(runtime.inMinutes),
      ?series.certification,
    ];
    final sizeFacts = [
      if (series.sizeOnDisk > 0)
        strings.sizeOnDisk(formatBytes(context, series.sizeOnDisk)),
      if (series.episodeFileCount > 0)
        strings.episodeFiles(series.episodeFileCount),
    ];
    final rating = series.ratings.firstOrNull;
    final oneDecimal = NumberFormat.decimalPatternDigits(
      locale: strings.localeName,
      decimalDigits: 1,
    );
    final backdropImage = _firstOf(series.images, const [
      MediaImageType.fanart,
      MediaImageType.banner,
    ]);
    final logoImage = _firstOf(series.images, const [MediaImageType.clearlogo]);
    final backdrop = backdropImage == null
        ? null
        : artworkImageOf(context, sources.artwork, backdropImage);
    final logo = backdrop == null || logoImage == null
        ? null
        : artworkImageOf(context, sources.artwork, logoImage);
    final action = switch (primary) {
      SeriesPrimary.search => TitleAction.button(
        label: strings.automaticSearch,
        icon: Icons.search,
        onPressed: isStale || (searching ?? false)
            ? null
            : () => unawaited(
                startCommand(context, ref, key, CommandAction.search),
              ),
      ),
      SeriesPrimary.downloading => TitleAction.status(
        label: ui.stateDownloading,
        icon: ItemState.downloading.stateIcon,
        tone: ItemState.downloading.tone(context),
      ),
      SeriesPrimary.airsTonight => TitleAction.status(
        label: strings.airsTonight(formatTime(context, series.nextAiring!)),
        icon: Icons.event,
      ),
      SeriesPrimary.available => TitleAction.status(
        label: strings.availableNow,
        icon: ItemState.downloaded.stateIcon,
        tone: ItemState.downloaded.tone(context),
      ),
      SeriesPrimary.unreleased => TitleAction.status(
        label: ui.stateUnreleased,
        icon: ItemState.unreleased.stateIcon,
        tone: ItemState.unreleased.tone(context),
      ),
      null => null,
    };
    return TitleHeader(
      title: series.title,
      backdrop: backdrop,
      logo: logo,
      poster: ArtworkPoster(
        kind: MediaKind.series,
        images: series.images,
        artwork: sources.artwork,
        width: TitleHeader.posterWidth,
        title: series.title,
        full: true,
      ),
      heroTag: ('title-poster', series.ref),
      factLine: [
        if (facts.isNotEmpty) facts.join(strings.separator),
        if (sizeFacts.isNotEmpty) sizeFacts.join(strings.separator),
      ].join('\n'),
      rating: rating == null
          ? null
          : '${strings.rating} ${oneDecimal.format(rating.value)}',
      chips: [
        SeriesStatusChip(series.status),
        if (switch (primary) {
          SeriesPrimary.downloading || SeriesPrimary.unreleased => false,
          SeriesPrimary.available => news?.caughtUp ?? false,
          SeriesPrimary.search || SeriesPrimary.airsTonight || null => true,
        })
          ItemStateLine(series.state, caughtUp: news?.caughtUp ?? false),
        if (news case SeriesNews(hasNew: true, :final newCount))
          NewMarker(count: newCount),
        for (final genre in series.genres.take(2))
          Chip(visualDensity: VisualDensity.compact, label: Text(genre)),
      ],
      action: action,
    );
  }
}

class SeriesStatusChip extends StatelessWidget {
  const SeriesStatusChip(this.status, {super.key});

  final SeriesStatus status;

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    final look = seriesStatusLook(context, strings, status);
    if (look == null) return const SizedBox.shrink();
    return Semantics(
      button: true,
      label: strings.statusChipLabel(look.label),
      excludeSemantics: true,
      onTap: () => unawaited(_explain(context, look)),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => unawaited(_explain(context, look)),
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

  Future<void> _explain(BuildContext context, SeriesStatusLook look) =>
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: Icon(look.icon, color: look.tone.accent),
          title: Text(look.label),
          content: Text(look.meaning),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(SonarrLocalizations.of(context).closeSheet),
            ),
          ],
        ),
      );
}

String whenText(
  BuildContext context,
  SonarrLocalizations strings,
  DateTime date,
  DateTime now,
) => showRelativeDates(context)
    ? relativeText(strings, date, now)
    : formatDay(context, date);

String relativeText(SonarrLocalizations strings, DateTime date, DateTime now) {
  final relative = relativeDate(date, now);
  return switch (relative.unit) {
    RelativeUnit.today => strings.relativeToday,
    RelativeUnit.tomorrow => strings.relativeTomorrow,
    RelativeUnit.yesterday => strings.relativeYesterday,
    RelativeUnit.days =>
      relative.future
          ? strings.relativeInDays(relative.count)
          : strings.relativeDaysAgo(relative.count),
    RelativeUnit.months =>
      relative.future
          ? strings.relativeInMonths(relative.count)
          : strings.relativeMonthsAgo(relative.count),
    RelativeUnit.years =>
      relative.future
          ? strings.relativeInYears(relative.count)
          : strings.relativeYearsAgo(relative.count),
  };
}

class AiringLine extends StatefulWidget {
  const AiringLine({
    required this.name,
    required this.icon,
    required this.date,
    super.key,
  });

  final String name;

  final IconData icon;

  final DateTime date;

  @override
  State<AiringLine> createState() => _AiringLineState();
}

class _AiringLineState extends State<AiringLine> {
  var _exact = false;

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    final relative = whenText(context, strings, widget.date, DateTime.now());
    final exact = formatDay(context, widget.date);
    final shown = strings.airingLine(widget.name, _exact ? exact : relative);
    void toggle() => setState(() => _exact = !_exact);
    return Semantics(
      button: true,
      label: strings.airingLine(
        widget.name,
        showRelativeDates(context) ? '$relative, $exact' : exact,
      ),
      hint: strings.airingHint,
      excludeSemantics: true,
      onTap: toggle,
      child: InkWell(
        onTap: toggle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _target),
          child: Row(
            children: [
              Icon(
                widget.icon,
                size: MediaQuery.textScalerOf(context).scale(20),
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(shown)),
            ],
          ),
        ),
      ),
    );
  }
}

String linkName(SonarrLocalizations strings, SeriesLinkSite site) =>
    switch (site) {
      SeriesLinkSite.tvdb => strings.linkTvdb,
      SeriesLinkSite.imdb => strings.linkImdb,
      SeriesLinkSite.tmdb => strings.linkTmdb,
      SeriesLinkSite.tvMaze => strings.linkTvMaze,
      SeriesLinkSite.trakt => strings.linkTrakt,
      SeriesLinkSite.mdbList => strings.linkMdbList,
    };

class SeriesLinks extends StatelessWidget {
  const SeriesLinks(this.links, {super.key});

  final List<SeriesLink> links;

  @override
  Widget build(BuildContext context) {
    if (links.isEmpty) return const SizedBox.shrink();
    final strings = SonarrLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            strings.linksTitle,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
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

  final SeriesLink link;

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    final name = linkName(strings, link.site);
    void open() => unawaited(
      openExternalPage(
        context,
        link.url,
        failedMessage: strings.linkFailed('${link.url}'),
      ),
    );
    return Semantics(
      button: true,
      label: strings.linkOpen(name),
      excludeSemantics: true,
      onTap: open,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(_target, _target),
        ),
        onPressed: open,
        icon: const Icon(Icons.open_in_new, size: 18),
        label: Text(name),
      ),
    );
  }
}

class AlternateTitlesButton extends StatelessWidget {
  const AlternateTitlesButton(this.titles, {super.key});

  final List<AlternateTitle> titles;

  @override
  Widget build(BuildContext context) {
    if (titles.isEmpty) return const SizedBox.shrink();
    final strings = SonarrLocalizations.of(context);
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
        label: Text(strings.alternateTitlesButton(titles.length)),
      ),
    );
  }
}

class _AlternateTitlesSheet extends StatelessWidget {
  const _AlternateTitlesSheet(this.titles);

  final List<AlternateTitle> titles;

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Semantics(
            header: true,
            child: Text(
              strings.alternateTitles,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final title in titles)
                ListTile(
                  title: Text(title.title),
                  subtitle: Text(_detail(strings, title)),
                ),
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
              child: Text(strings.closeSheet),
            ),
          ),
        ),
      ],
    );
  }

  String _detail(SonarrLocalizations strings, AlternateTitle title) {
    final season = title.seasonNumber;
    final scene = title.sceneSeasonNumber;
    final origin = title.sceneOrigin;
    return [
      if (season == null)
        strings.alternateAllSeasons
      else
        seasonName(strings, season),
      if (scene != null && scene != season) strings.alternateSceneSeason(scene),
      if (origin != null) strings.alternateSceneOrigin(origin),
    ].join(strings.separator);
  }
}

class ExpandableText extends StatefulWidget {
  const ExpandableText(this.text, {this.collapsedLines = 4, super.key});

  final String text;

  final int collapsedLines;

  @override
  State<ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<ExpandableText> {
  var _expanded = false;

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    final style = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          textDirection: Directionality.of(context),
          textScaler: scaler,
          maxLines: widget.collapsedLines,
        )..layout(maxWidth: constraints.maxWidth);
        final overflows = painter.didExceedMaxLines;
        painter.dispose();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.text,
              maxLines: _expanded || !overflows ? null : widget.collapsedLines,
              overflow: _expanded ? TextOverflow.clip : TextOverflow.ellipsis,
            ),
            if (overflows)
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(_target, _target),
                ),
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(
                  _expanded ? strings.overviewLess : strings.overviewMore,
                ),
              ),
          ],
        );
      },
    );
  }
}

class ExpandableFacts extends StatefulWidget {
  const ExpandableFacts(this.facts, {super.key});

  final List<(String, String)> facts;

  @override
  State<ExpandableFacts> createState() => _ExpandableFactsState();
}

class _ExpandableFactsState extends State<ExpandableFacts> {
  var _expanded = false;

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_expanded) FactList(widget.facts),
        TextButton.icon(
          style: TextButton.styleFrom(
            minimumSize: const Size(_target, _target),
          ),
          onPressed: () => setState(() => _expanded = !_expanded),
          icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
          label: Text(
            _expanded ? strings.showFewerDetails : strings.showMoreDetails,
          ),
        ),
      ],
    );
  }
}

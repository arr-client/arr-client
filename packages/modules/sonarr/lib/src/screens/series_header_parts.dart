library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';
import 'labels.dart';
import 'series_facts.dart';

const _target = 48.0;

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

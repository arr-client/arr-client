import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../l10n/generated/seerr_localizations.dart';
import '../request_sends.dart';
import '../seasons_controller.dart';
import '../seerr_source.dart';
import '../title_controller.dart';
import '../title_parts.dart';
import 'manage_changes.dart';
import 'manage_parts.dart';
import 'manage_rules.dart';
import 'send_change.dart';

class ReportIssueScreen extends ConsumerStatefulWidget {
  const ReportIssueScreen({
    required this.source,
    required this.wanted,
    super.key,
  });

  final SeerrSource source;

  final DiscoveryRef wanted;

  @override
  ConsumerState<ReportIssueScreen> createState() => _ReportIssueScreenState();
}

class _ReportIssueScreenState extends ConsumerState<ReportIssueScreen> {
  final _message = TextEditingController();
  var _type = IssueType.video;
  int? _season;
  int? _episode;
  int? _shownSeason;
  int? _shownEpisode;

  TitleKey get _key => (widget.source, widget.wanted);

  ChangeKey get _change => (
    instanceId: widget.source.instanceId,
    kind: ChangeKind.report,
    target: widget.wanted,
  );

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _refresh() {
    ref
      ..invalidate(seasonsProvider)
      ..invalidate(seasonEpisodesProvider);
    return ref.read(titleProvider(_key).notifier).refresh();
  }

  Future<void> _send(DiscoveryTitle title) async {
    final strings = SeerrLocalizations.of(context);
    final message = _message.text.trim();
    if (message.isEmpty) return;
    if (ref.read(manageSendsProvider)[_change] == SendMark.unknown) {
      final confirmed = await showConfirmDialog(
        context,
        title: strings.reportAgainTitle,
        target: title.title,
        consequence: strings.reportUnknown,
        confirmLabel: strings.sendAgain,
        destructive: false,
      );
      if (!confirmed || !mounted) return;
    }
    final source = widget.source;
    final type = _type;
    final season = _shownSeason;
    final episode = season == null ? null : _shownEpisode;
    final sending = ref
        .read(manageSendsProvider.notifier)
        .send<Issue>(
          source,
          ChangeKind.report,
          widget.wanted,
          () => source.requests.reportIssue(
            title,
            type,
            message,
            season: season,
            episode: episode,
          ),
        );
    if (sending == null) return;
    final route = ModalRoute.of(context);
    final result = await reportChange<Issue>(
      context,
      sending: sending,
      accepted: strings.reported(title.title),
      unknown: strings.reportOutcomeUnknown(title.title),
      refused: (reason) => strings.reportRefused(title.title, reason),
    );
    if (result is Ok && mounted && (route?.isCurrent ?? false)) {
      await Navigator.maybePop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final state = ref.watch(titleProvider(_key));
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.reportIssue),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.refresh,
            onPressed: () => unawaited(_refresh()),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: StateScaffold<TitlePage>(
          state: state,
          itemId: widget.wanted,
          onRetry: () => unawaited(_refresh()),
          builder: (context, page, {required isStale}) =>
              _form(context, page, isStale: isStale),
        ),
      ),
    );
  }

  List<Widget> _where(BuildContext context, DiscoveryTitle title) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final seasons = ref.watch(
      seasonsProvider((
        source: widget.source,
        tmdbId: widget.wanted.tmdbId,
        is4k: false,
      )),
    );
    final numbers = switch (seasons) {
      AsyncData(value: Ok(:final value)) => [
        for (final season in value.seasons)
          if (season.number > 0) season.number,
      ],
      _ => const <int>[],
    };
    _shownSeason = null;
    _shownEpisode = null;
    final failed = switch (seasons) {
      AsyncData(value: Err()) || AsyncError() => true,
      _ => false,
    };
    return [
      const SizedBox(height: 16),
      Text(strings.reportWhereHeading, style: theme.textTheme.titleSmall),
      const SizedBox(height: 8),
      if (failed)
        Semantics(liveRegion: true, child: Text(strings.reportSeasonsUnread))
      else if (seasons is AsyncLoading<Object?>)
        Center(
          child: CircularProgressIndicator(
            semanticsLabel: UiLocalizations.of(context).loading,
          ),
        )
      else if (numbers.isNotEmpty) ...[
        _Pick(
          label: strings.reportSeasonLabel,
          value: numbers.contains(_season) ? _season : null,
          none: strings.reportWholeSeries,
          options: {
            for (final number in numbers) number: strings.seasonNumber(number),
          },
          onChanged: (number) => setState(() {
            _season = number;
            _episode = null;
          }),
        ),
        if (_season case final season? when numbers.contains(season))
          ..._episodes(context, season),
      ],
    ];
  }

  List<Widget> _episodes(BuildContext context, int season) {
    final strings = SeerrLocalizations.of(context);
    final episodes = ref.watch(
      seasonEpisodesProvider((
        source: widget.source,
        tmdbId: widget.wanted.tmdbId,
        number: season,
      )),
    );
    final numbers = switch (episodes) {
      AsyncData(value: Ok(:final value)) => [
        for (final episode in value.episodes)
          if (episode.number > 0) episode.number,
      ],
      _ => const <int>[],
    };
    _shownSeason = season;
    final failed = switch (episodes) {
      AsyncData(value: Err()) || AsyncError() => true,
      _ => false,
    };
    if (numbers.contains(_episode)) _shownEpisode = _episode;
    return [
      const SizedBox(height: 12),
      if (failed)
        Semantics(liveRegion: true, child: Text(strings.reportEpisodesUnread))
      else if (episodes is AsyncLoading<Object?>)
        Semantics(liveRegion: true, child: Text(strings.reportEpisodesLoading))
      else if (numbers.isNotEmpty)
        _Pick(
          label: strings.reportEpisodeLabel,
          value: numbers.contains(_episode) ? _episode : null,
          none: strings.reportWholeSeason,
          options: {
            for (final number in numbers) number: strings.episodeNumber(number),
          },
          onChanged: (number) => setState(() => _episode = number),
        ),
    ];
  }

  Widget _form(BuildContext context, TitlePage page, {required bool isStale}) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final title = page.title;
    final user = page.user;
    final mark = ref.watch(manageSendsProvider)[_change];
    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        padding: EdgeInsets.all(screenMargin(constraints.maxWidth)),
        children: [
          Text(title.title, style: theme.textTheme.titleLarge),
          Text(titleFacts(strings, title)),
          const SizedBox(height: 16),
          if (page.userFailure case final failure?)
            PermissionsUnread(
              failure: failure,
              onRetry: () => unawaited(_refresh()),
            )
          else if (user == null || !mayReport(user))
            Text(strings.reportRefusedAccount)
          else if (title.mediaId == null)
            Text(strings.reportUnknownTitle)
          else ...[
            Text(strings.issueTypeHeading, style: theme.textTheme.titleSmall),
            Wrap(
              spacing: 8,
              children: [
                for (final type in IssueType.values)
                  WrappingChip.choice(
                    label: issueTypeLabel(strings, type),
                    selected: _type == type,
                    onSelected: (_) => setState(() => _type = type),
                  ),
              ],
            ),
            if (title.mediaType == DiscoveryMediaType.series)
              ..._where(context, title),
            const SizedBox(height: 16),
            TextField(
              controller: _message,
              minLines: 3,
              maxLines: 8,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: strings.issueMessageLabel,
                border: const OutlineInputBorder(),
              ),
            ),
            if (mark == SendMark.unknown) ...[
              const SizedBox(height: 8),
              Semantics(liveRegion: true, child: Text(strings.reportUnknown)),
            ],
            const SizedBox(height: 16),
            ValueListenableBuilder(
              valueListenable: _message,
              builder: (context, value, _) => FilledButton(
                onPressed:
                    isStale ||
                        mark == SendMark.sending ||
                        value.text.trim().isEmpty
                    ? null
                    : () => unawaited(_send(title)),
                child: Text(
                  mark == SendMark.sending
                      ? strings.reportSending
                      : strings.sendReport,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Pick extends StatelessWidget {
  const _Pick({
    required this.label,
    required this.value,
    required this.none,
    required this.options,
    required this.onChanged,
  });

  final String label;

  final int? value;

  final String none;

  final Map<int, String> options;

  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) => InputDecorator(
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<int?>(
        isExpanded: true,
        value: value,
        items: [
          DropdownMenuItem<int?>(child: Text(none)),
          for (final MapEntry(:key, value: text) in options.entries)
            DropdownMenuItem<int?>(value: key, child: Text(text)),
        ],
        onChanged: onChanged,
      ),
    ),
  );
}

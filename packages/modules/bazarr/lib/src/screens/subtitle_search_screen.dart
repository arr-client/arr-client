import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import '../subtitles_route.dart';
import 'labels.dart';
import 'read_controllers.dart';
import 'request_note.dart';
import 'requests.dart';
import 'subtitle_match.dart';
import 'title_actions.dart';

class SubtitleSearchScreen extends ConsumerStatefulWidget {
  const SubtitleSearchScreen({
    required this.target,
    required this.name,
    super.key,
  });

  final MediaKey target;

  final String name;

  @override
  ConsumerState<SubtitleSearchScreen> createState() =>
      _SubtitleSearchScreenState();
}

class _SubtitleSearchScreenState extends ConsumerState<SubtitleSearchScreen> {
  final _asked = <SubtitleCandidate>{};
  final _expanded = <SubtitleCandidate>{};
  var _bestFirst = true;

  Future<void> _download(SubtitleCandidate candidate) async {
    setState(() => _asked.add(candidate));
    final taken = await downloadSubtitle(
      context,
      ref,
      widget.target,
      widget.name,
      candidate,
    );
    if (!taken && mounted) setState(() => _asked.remove(candidate));
  }

  void _searchAgain() {
    setState(_asked.clear);
    unawaited(
      ref.read(candidatesProvider(widget.target).notifier).searchAgain(),
    );
  }

  static bool _nothingFound(ViewState<List<SubtitleCandidate>> state) =>
      switch (state) {
        ViewData(:final value, staleness: null) => value.isEmpty,
        _ => false,
      };

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final target = widget.target;
    final state = ref.watch(candidatesProvider(target));
    final video = switch (ref.watch(titleProvider(target))) {
      ViewData(:final value) => videoFileName(value.videoPath),
      _ => null,
    };
    final request = ref.watch(
      requestsProvider,
    )[(instanceId: target.source.instanceId, media: target.media)];
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.manualSearch),
        actions: [
          IconButton(
            tooltip: strings.searchAgain,
            icon: const Icon(Icons.refresh),
            onPressed: state is ViewLoading ? null : _searchAgain,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: state is ViewLoading<List<SubtitleCandidate>>
            ? ProgressMessage(message: strings.searching)
            : _nothingFound(state)
            ? _nothing()
            : StateScaffold<List<SubtitleCandidate>>(
                state: state,
                onRetry: _searchAgain,
                itemId: target.media,
                isEmpty: (candidates) => candidates.isEmpty,
                emptyMessage: strings.searchNoneStale,
                builder: (_, candidates, {required isStale}) => _results(
                  _bestFirst ? bestMatchFirst(candidates) : candidates,
                  request,
                  video: video,
                  enabled: !isStale && request?.isBusy != true,
                ),
              ),
      ),
    );
  }

  Widget _nothing() {
    final strings = BazarrLocalizations.of(context);
    return EmptyState(
      icon: Icons.inbox_outlined,
      message: strings.searchNone,
      actions: [
        EmptyAction(
          icon: Icons.dns_outlined,
          label: strings.seeProviders,
          onPressed: () => unawaited(
            context.push<void>(
              providersRoute(widget.target.source.instanceId).location,
            ),
          ),
        ),
      ],
    );
  }

  Widget _results(
    List<SubtitleCandidate> candidates,
    RequestState? request, {
    required String? video,
    required bool enabled,
  }) {
    final strings = BazarrLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => ListView.separated(
        padding: EdgeInsets.symmetric(
          horizontal: screenMargin(constraints.maxWidth),
          vertical: 8,
        ),
        itemCount: candidates.length + 2,
        separatorBuilder: (context, index) =>
            index <= 1 ? const SizedBox.shrink() : const Divider(height: 1),
        itemBuilder: (context, index) {
          if (index == 0) {
            return request == null
                ? const SizedBox.shrink()
                : RequestNote(
                    state: request,
                    name: widget.name,
                    actionLabel: strings.backToSubtitles,
                    actionIcon: Icons.arrow_back,
                    onAction: () => Navigator.of(context).pop(),
                    onOpenTasks: () => unawaited(
                      context.push<void>(
                        tasksLocation(widget.target.source.instanceId),
                      ),
                    ),
                  );
          }
          if (index == 1) return _header(video);
          final candidate = candidates[index - 2];
          return _Candidate(
            candidate: candidate,
            asked: _asked.contains(candidate),
            onDownload: enabled ? () => unawaited(_download(candidate)) : null,
            expanded: _expanded.contains(candidate),
            onToggle: () => setState(() {
              if (!_expanded.remove(candidate)) _expanded.add(candidate);
            }),
          );
        },
      ),
    );
  }

  Widget _header(String? video) {
    final strings = BazarrLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (video != null) Text(strings.yourVideo(video)),
          Text(
            strings.matchBands(goodMatchMin, fairMatchMin, goodMatchMin - 1),
          ),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(strings.sortBestMatch),
                selected: _bestFirst,
                onSelected: (_) => setState(() => _bestFirst = true),
              ),
              ChoiceChip(
                label: Text(strings.sortServerOrder),
                selected: !_bestFirst,
                onSelected: (_) => setState(() => _bestFirst = false),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Candidate extends StatelessWidget {
  const _Candidate({
    required this.candidate,
    required this.asked,
    required this.onDownload,
    required this.expanded,
    required this.onToggle,
  });

  final SubtitleCandidate candidate;
  final bool asked;
  final VoidCallback? onDownload;
  final bool expanded;
  final VoidCallback onToggle;

  static String? _properties(List<String> properties) =>
      serverText(properties.join(', ').replaceAll('_', ' '));

  Widget _score(BuildContext context, BazarrLocalizations strings) {
    final band = matchBandOf(candidate.score);
    final percent = matchPercent(candidate.score);
    if (band == null || percent == null) {
      return Text(strings.candidateScore(candidate.score));
    }
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          StateChip(
            tone: band.tone(context),
            icon: band.icon,
            text: band.word(strings),
          ),
          Text(strings.matchPercent(percent)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    final provider = serverText(candidate.provider) ?? strings.untitled;
    final language = languageLabel(strings, candidate.language);
    final releases = [
      for (final release in candidate.releases) ?serverText(release),
    ];
    final shownCount = expanded
        ? releases.length
        : releases.length.clamp(0, alsoLinesShown + 1);
    final hidden = releases.length - shownCount;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _score(context, strings),
                Text(provider, style: theme.textTheme.titleSmall),
                Text(strings.historyLanguage(language)),
                for (final (index, release)
                    in releases.take(shownCount).indexed)
                  Text(
                    index == 0
                        ? strings.releaseName(release)
                        : strings.alsoRelease(release),
                  ),
                if (serverText(candidate.uploader) case final uploader?)
                  Text(strings.uploadedBy(uploader)),
                if (_properties(candidate.matches) case final matches?)
                  Text(strings.matches(matches)),
                if (_properties(candidate.dontMatches) case final others?)
                  Text(strings.doesNotMatch(others)),
              ],
            ),
          ),
          if (hidden > 0 || expanded)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: onToggle,
                icon: Icon(expanded ? Icons.expand_less : Icons.expand_more),
                label: Text(
                  expanded
                      ? strings.alsoShowFewer
                      : strings.alsoShowMore(hidden),
                ),
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: asked
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(strings.downloadAsked),
                  )
                : TextButton.icon(
                    onPressed: onDownload,
                    icon: const Icon(Icons.download),
                    label: Text(
                      strings.download,
                      semanticsLabel: strings.downloadFrom(language, provider),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

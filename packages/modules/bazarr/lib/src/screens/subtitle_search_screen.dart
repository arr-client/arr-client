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
    ref.watch(titleProvider(target));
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
            ? StateMessage(
                icon: Icons.inbox_outlined,
                message: strings.searchNone,
                action: FilledButton.icon(
                  onPressed: () => unawaited(
                    context.push<void>(
                      providersRoute(target.source.instanceId).location,
                    ),
                  ),
                  icon: const Icon(Icons.dns_outlined),
                  label: Text(strings.seeProviders),
                ),
              )
            : StateScaffold<List<SubtitleCandidate>>(
                state: state,
                onRetry: _searchAgain,
                itemId: target.media,
                isEmpty: (candidates) => candidates.isEmpty,
                emptyMessage: strings.searchNone,
                builder: (_, candidates, {required isStale}) => _results(
                  candidates,
                  request,
                  enabled: !isStale && request?.isBusy != true,
                ),
              ),
      ),
    );
  }

  Widget _results(
    List<SubtitleCandidate> candidates,
    RequestState? request, {
    required bool enabled,
  }) {
    final strings = BazarrLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => ListView.separated(
        padding: EdgeInsets.symmetric(
          horizontal: screenMargin(constraints.maxWidth),
          vertical: 8,
        ),
        itemCount: candidates.length + 1,
        separatorBuilder: (context, index) =>
            index == 0 ? const SizedBox.shrink() : const Divider(height: 1),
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
          final candidate = candidates[index - 1];
          return _Candidate(
            candidate: candidate,
            asked: _asked.contains(candidate),
            onDownload: enabled ? () => unawaited(_download(candidate)) : null,
          );
        },
      ),
    );
  }
}

class _Candidate extends StatelessWidget {
  const _Candidate({
    required this.candidate,
    required this.asked,
    required this.onDownload,
  });

  final SubtitleCandidate candidate;
  final bool asked;
  final VoidCallback? onDownload;

  static String? _properties(List<String> properties) =>
      serverText(properties.join(', ').replaceAll('_', ' '));

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    final provider = serverText(candidate.provider) ?? strings.untitled;
    final language = languageLabel(strings, candidate.language);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(provider, style: theme.textTheme.titleSmall),
          Text(strings.historyLanguage(language)),
          Text(strings.candidateScore(candidate.score)),
          if (_properties(candidate.matches) case final matches?)
            Text(strings.matches(matches)),
          if (_properties(candidate.dontMatches) case final others?)
            Text(strings.doesNotMatch(others)),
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

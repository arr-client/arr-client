library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import 'grab_release.dart';

typedef OverrideChoice = ({
  ItemRef series,
  String seriesTitle,
  int season,
  List<Episode> episodes,
});

bool canOverride(ActiveInstance instance, Release release) =>
    !release.downloadAllowed &&
    release.rawJson['quality'] is Map &&
    release.rawJson['languages'] is List &&
    instance.capability(CapabilityKind.release) is ReleaseControls &&
    instance.capability(CapabilityKind.library) != null;

Future<void> overrideRelease(
  BuildContext context,
  WidgetRef ref,
  ActiveInstance instance,
  MediaTarget target,
  Release release,
) async {
  final library = instance.capability(CapabilityKind.library);
  if (library == null) return;
  final choice = await showDialog<OverrideChoice>(
    context: context,
    builder: (context) =>
        _OverrideDialog(library: library, target: target, release: release),
  );
  if (choice == null || !context.mounted) return;
  final strings = AppLocalizations.of(context);
  final title = releaseTitle(context, release);
  final reasons = releaseRejections(context, release);
  final confirmed = await showConfirmDialog(
    context,
    title: strings.releaseOverrideConfirmTitle,
    target: strings.releaseOverrideConfirmTarget(
      title,
      choice.seriesTitle,
      choice.season,
      [for (final episode in choice.episodes) episode.episodeNumber].join(', '),
    ),
    consequence: [
      if (reasons.isNotEmpty) strings.releaseConfirmReasons(reasons.join('\n')),
      strings.releaseOverrideConfirm,
    ].join('\n\n'),
    confirmLabel: strings.releaseOverrideButton,
    destructive: false,
  );
  if (!confirmed || !context.mounted) return;
  await grabRelease(
    context,
    ref,
    instance,
    release,
    match: ReleaseMatch(
      seriesId: choice.series.remoteId,
      episodeIds: [for (final episode in choice.episodes) episode.ref.remoteId],
    ),
  );
}

class _OverrideDialog extends StatefulWidget {
  const _OverrideDialog({
    required this.library,
    required this.target,
    required this.release,
  });

  final LibraryProvider library;
  final MediaTarget target;
  final Release release;

  @override
  State<_OverrideDialog> createState() => _OverrideDialogState();
}

class _OverrideDialogState extends State<_OverrideDialog> {
  ItemRef? _series;
  String _seriesTitle = '';
  List<Episode>? _episodes;
  ServiceFailure? _failure;
  int? _season;
  final _chosen = <int>{};

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _failure = null;
      _episodes = null;
    });
    final target = widget.target.item;
    try {
      var series = target;
      String? title;
      if (target.kind != MediaKind.series) {
        switch (await widget.library.item(target)) {
          case Ok(:final value):
            final parent = value.parent;
            if (parent == null) {
              _fail(const MalformedResponse());
              return;
            }
            series = parent;
            title = value.parentTitle;
          case Err(:final error):
            _fail(error);
            return;
        }
      }
      if (title == null) {
        switch (await widget.library.item(series)) {
          case Ok(:final value):
            title = value.title;
          case Err(:final error):
            _fail(error);
            return;
        }
      }
      switch (await widget.library.children(series)) {
        case Ok(:final value):
          if (!mounted) return;
          final episodes = value.whereType<Episode>().toList();
          setState(() {
            _series = series;
            _seriesTitle = title ?? '';
            _episodes = episodes;
            _start(episodes);
          });
        case Err(:final error):
          _fail(error);
      }
    } catch (_) {
      _fail(const MalformedResponse());
    }
  }

  void _start(List<Episode> episodes) {
    final target = widget.target;
    final searched = episodes
        .where((episode) => episode.ref == target.item)
        .firstOrNull;
    _season =
        searched?.seasonNumber ??
        target.seasonNumber ??
        (episodes.isEmpty ? null : episodes.first.seasonNumber);
    _chosen
      ..clear()
      ..addAll([
        if (searched != null) searched.ref.remoteId,
        if (searched == null && widget.release.fullSeason)
          for (final episode in episodes)
            if (episode.seasonNumber == _season) episode.ref.remoteId,
      ]);
  }

  void _fail(ServiceFailure failure) {
    if (mounted) setState(() => _failure = failure);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final episodes = _episodes;
    final failure = _failure;
    final series = _series;
    final seasons = {
      for (final episode in episodes ?? const <Episode>[]) episode.seasonNumber,
    }.toList()..sort();
    final shown = [
      for (final episode in episodes ?? const <Episode>[])
        if (episode.seasonNumber == _season) episode,
    ]..sort((a, b) => a.episodeNumber.compareTo(b.episodeNumber));
    final picked = [
      for (final episode in shown)
        if (_chosen.contains(episode.ref.remoteId)) episode,
    ];

    return AlertDialog(
      title: Text(strings.releaseOverrideTitle),
      scrollable: true,
      content: SizedBox(
        width: double.maxFinite,
        child: failure != null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Text(failureMessage(context, failure)),
                  ),
                  TextButton(
                    onPressed: () => unawaited(_load()),
                    child: Text(ui.retry),
                  ),
                ],
              )
            : episodes == null
            ? Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: strings.releaseOverrideLoading,
                  ),
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(releaseTitle(context, widget.release)),
                  const SizedBox(height: 8),
                  Text(strings.releaseOverrideSeries(_seriesTitle)),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    initialValue: seasons.contains(_season) ? _season : null,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: strings.releaseOverrideSeason,
                      border: const OutlineInputBorder(),
                    ),
                    items: [
                      for (final season in seasons)
                        DropdownMenuItem(
                          value: season,
                          child: Text(
                            season == 0
                                ? strings.releaseOverrideSpecials
                                : strings.releaseOverrideSeasonName(season),
                          ),
                        ),
                    ],
                    onChanged: (season) => setState(() {
                      _season = season;
                      _chosen.clear();
                    }),
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    header: true,
                    child: Text(
                      strings.releaseOverrideEpisodes,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  if (shown.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(strings.releaseOverrideNoEpisodes),
                    ),
                  for (final episode in shown)
                    CheckboxListTile(
                      key: ValueKey(episode.ref),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _chosen.contains(episode.ref.remoteId),
                      title: Text(
                        strings.releaseOverrideEpisode(
                          episode.episodeNumber,
                          serverText(episode.title) ?? '',
                        ),
                      ),
                      onChanged: (on) => setState(() {
                        if (on ?? false) {
                          _chosen.add(episode.ref.remoteId);
                        } else {
                          _chosen.remove(episode.ref.remoteId);
                        }
                      }),
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(ui.cancel),
        ),
        FilledButton(
          onPressed: series == null || picked.isEmpty || _season == null
              ? null
              : () => Navigator.pop<OverrideChoice>(context, (
                  series: series,
                  seriesTitle: _seriesTitle,
                  season: _season!,
                  episodes: picked,
                )),
          child: Text(strings.releaseOverrideContinue),
        ),
      ],
    );
  }
}

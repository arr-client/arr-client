import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../format/episode_numbering.dart';
import '../format/format_bytes.dart';
import '../format/format_duration.dart';
import '../l10n/generated/ui_localizations.dart';
import 'release_text.dart';

enum GrabMark { sending, accepted, unknown }

class ReleaseSelection {
  const ReleaseSelection({
    required this.selected,
    required this.onChanged,
    this.note,
  });

  final bool selected;

  final ValueChanged<bool>? onChanged;

  final String? note;
}

class ReleaseRow extends StatelessWidget {
  const ReleaseRow({
    required this.release,
    required this.mark,
    required this.unknownNote,
    required this.onGrab,
    this.showScore = true,
    this.extraFacts = const [],
    this.onOverride,
    this.selection,
    this.badge,
    super.key,
  });

  final Release release;

  final GrabMark? mark;

  final String unknownNote;

  final VoidCallback? onGrab;

  final bool showScore;

  final List<String> extraFacts;

  final VoidCallback? onOverride;

  final ReleaseSelection? selection;

  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final strings = UiLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final title = releaseTitle(context, release);
    final age = release.ageHours;
    final languages = releaseLanguageNames(release);
    final facts = [
      if (releaseIndexerName(release) case final name?)
        strings.releaseIndexer(name),
      switch (release.protocol) {
        DownloadProtocol.torrent => strings.releaseTorrent,
        DownloadProtocol.usenet => strings.releaseUsenet,
        DownloadProtocol.unknown => null,
      },
      if (release.size > 0)
        strings.releaseSize(formatBytes(context, release.size)),
      if (age.isFinite && age >= 0)
        strings.releaseAge(
          formatDuration(context, Duration(minutes: (age * 60).round())),
        ),
      releaseNumberingText(context, release),
      if (releaseQualityName(release) case final name?)
        strings.releaseQuality(name),
      if (languages.isNotEmpty) strings.releaseLanguages(languages.join(', ')),
      if (release.protocol != DownloadProtocol.usenet) ...[
        if (release.seeders case final count?) strings.releaseSeeders(count),
        if (release.leechers case final count?) strings.releaseLeechers(count),
      ],
      if (showScore) strings.releaseScore(release.score),
      if (release.fullSeason) strings.releaseSeasonPack,
      if (releaseFlagNames(context, release) case final names
          when names.isNotEmpty)
        strings.releaseFlags(names.join(', ')),
      ...extraFacts,
    ].nonNulls;
    final reasons = releaseRejections(context, release);
    final note = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ?badge,
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 4),
                for (final fact in facts) Text(fact, style: note),
                if (reasons.isNotEmpty || !release.downloadAllowed) ...[
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.warning_amber,
                        size: MediaQuery.textScalerOf(context).scale(16),
                        color: colors.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!release.downloadAllowed)
                              Text(strings.releaseUnmatched),
                            if (reasons.isNotEmpty) ...[
                              Text(strings.releaseRejected),
                              for (final reason in reasons) Text(reason),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
                if (mark == GrabMark.unknown) ...[
                  const SizedBox(height: 8),
                  Text(unknownNote),
                ],
              ],
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: switch (mark) {
              GrabMark.sending => _Status(
                strings.releaseGrabSending,
                const SizedBox.square(
                  dimension: 16,
                  child: ExcludeSemantics(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
              GrabMark.accepted => _Status(
                strings.releaseGrabSent,
                const Icon(Icons.check, size: 16),
              ),
              GrabMark.unknown || null when selection != null => _Select(
                title: title,
                selection: selection!,
              ),
              GrabMark.unknown || null => Wrap(
                alignment: WrapAlignment.end,
                children: [
                  if (onOverride != null)
                    TextButton(
                      onPressed: onOverride,
                      child: Text(
                        strings.releaseOverride,
                        semanticsLabel: strings.releaseOverrideOf(title),
                      ),
                    ),
                  TextButton(
                    onPressed: onGrab,
                    child: Text(
                      strings.releaseGrab,
                      semanticsLabel: strings.releaseGrabOf(title),
                    ),
                  ),
                ],
              ),
            },
          ),
        ],
      ),
    );
  }
}

class _Select extends StatelessWidget {
  const _Select({required this.title, required this.selection});

  final String title;
  final ReleaseSelection selection;

  @override
  Widget build(BuildContext context) {
    final strings = UiLocalizations.of(context);
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: selection.selected,
      onChanged: selection.onChanged == null
          ? null
          : (on) => selection.onChanged!(on ?? false),
      title: Text(
        strings.releaseSelect,
        semanticsLabel: strings.releaseSelectOf(title),
      ),
      subtitle: selection.note == null ? null : Text(selection.note!),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status(this.text, this.leading);

  final String text;
  final Widget leading;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: MergeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          leading,
          const SizedBox(width: 8),
          Flexible(child: Text(text)),
        ],
      ),
    ),
  );
}

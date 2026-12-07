import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/radarr_localizations.dart';

class MovieFiles extends StatelessWidget {
  const MovieFiles({
    required this.files,
    required this.onDelete,
    required this.onEdit,
    required this.onHistory,
    this.missing = false,
    super.key,
  });

  final bool missing;

  final List<MediaFile> files;

  final ValueChanged<MediaFile>? onDelete;

  final ValueChanged<MediaFile>? onEdit;

  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    final strings = RadarrLocalizations.of(context);
    if (files.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (missing) ...[
            const ItemStateLine(ItemState.missing),
            const SizedBox(height: 4),
          ],
          Text(strings.movieNoFile),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final file in files)
          MovieFileCard(
            file: file,
            onDelete: onDelete,
            onEdit: onEdit,
            onHistory: onHistory,
          ),
      ],
    );
  }
}

class MovieFileCard extends StatelessWidget {
  const MovieFileCard({
    required this.file,
    required this.onDelete,
    required this.onEdit,
    required this.onHistory,
    super.key,
  });

  final MediaFile file;

  final ValueChanged<MediaFile>? onDelete;

  final ValueChanged<MediaFile>? onEdit;

  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    final strings = RadarrLocalizations.of(context);
    final theme = Theme.of(context);
    final delete = onDelete;
    final edit = onEdit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (file.quality != null) ...[
          MovieFileCutoff(met: !file.qualityCutoffNotMet),
          const SizedBox(height: 8),
        ],
        FactList(movieFileFacts(context, strings, file)),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              icon: const Icon(Icons.edit_outlined),
              label: Text(strings.movieFileChange),
              onPressed: edit == null ? null : () => edit(file),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              icon: const Icon(Icons.history),
              label: Text(strings.movieFileHistory),
              onPressed: onHistory,
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: theme.colorScheme.error,
              ),
              icon: const Icon(Icons.delete_outline),
              label: Text(strings.movieDeleteFile),
              onPressed: delete == null ? null : () => delete(file),
            ),
          ],
        ),
      ],
    );
  }
}

class MovieFileCutoff extends StatelessWidget {
  const MovieFileCutoff({required this.met, super.key});

  final bool met;

  @override
  Widget build(BuildContext context) {
    final strings = RadarrLocalizations.of(context);
    final state = met ? ItemState.downloaded : ItemState.needsAttention;
    return StateChip(
      tone: state.tone(context),
      icon: state.stateIcon,
      text: met ? strings.movieFileCutoffMet : strings.movieFileCutoffNotMet,
    );
  }
}

List<(String, String)> movieFileFacts(
  BuildContext context,
  RadarrLocalizations strings,
  MediaFile file,
) {
  final video = [
    ?file.video,
    if (file.videoBitDepth case final depth?) strings.movieFileBitDepth(depth),
    ?file.dynamicRange,
  ];
  return [
    if (file.quality case final quality?)
      (strings.movieFileQuality, quality.name),
    if (file.size > 0) (strings.movieFileSize, formatBytes(context, file.size)),
    if (file.languages.isNotEmpty)
      (
        strings.movieFileLanguages,
        file.languages
            .map((language) => language.name)
            .join(strings.movieListSeparator),
      ),
    if (video.isNotEmpty)
      (strings.movieFileVideo, video.join(strings.movieListSeparator)),
    if (file.audio case final audio?) (strings.movieFileAudio, audio),
    if (file.audioLanguages case final languages?)
      (strings.movieFileAudioLanguages, languages),
    if (file.subtitles case final subtitles?)
      (strings.movieFileSubtitles, subtitles),
    if (file.mediaRunTime case final runTime?)
      (strings.movieFileRunTime, runTime),
    if (file.releaseGroup case final group?)
      (strings.movieFileReleaseGroup, group),
    if (file.sceneName case final scene?) (strings.movieFileSceneName, scene),
    if (file.customFormats.isNotEmpty)
      (
        strings.movieFileCustomFormats,
        file.customFormats.join(strings.movieListSeparator),
      ),
    if (file.customFormatScore case final score?)
      (strings.movieFileCustomFormatScore, '$score'),
    if (file.addedAt case final added?)
      (
        strings.movieFileDateAdded,
        strings.movieDateAndTime(
          formatDay(context, added),
          formatTime(context, added),
        ),
      ),
    if (file.relativePath case final name? when name != file.path)
      (strings.movieFileName, name),
    (strings.moviePath, file.path),
  ];
}

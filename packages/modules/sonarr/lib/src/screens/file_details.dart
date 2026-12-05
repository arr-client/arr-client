library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';
import '../models/series_file.dart';

Future<void> showFileDetails(
  BuildContext context,
  SeriesFile file,
  List<String> episodes,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (context) => _FileDetailsSheet(file: file, episodes: episodes),
);

class _FileDetailsSheet extends StatelessWidget {
  const _FileDetailsSheet({required this.file, required this.episodes});

  final SeriesFile file;
  final List<String> episodes;

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    final facts = <(String, String)>[
      (strings.pathReadOnly, file.path),
      if (episodes.isNotEmpty)
        (strings.episodes, episodes.join(strings.separator)),
      if (file.size > 0) (strings.size, formatBytes(context, file.size)),
      if (file.quality case final quality?) (strings.quality, quality.name),
      if (file.languages.isNotEmpty)
        (
          strings.languages,
          file.languages
              .map((language) => language.name)
              .join(strings.listSeparator),
        ),
      if (file.releaseGroup case final group?) (strings.releaseGroup, group),
      if (file.customFormats.isNotEmpty)
        (strings.customFormats, file.customFormats.join(strings.listSeparator)),
      if (file.customFormatScore case final score?)
        (strings.customFormatScore, '$score'),
      if (file.video case final video?) (strings.video, video),
      if (file.audio case final audio?) (strings.audio, audio),
      if (file.subtitles case final subtitles?) (strings.subtitles, subtitles),
      if (file.runTime case final runTime?) (strings.runTime, runTime),
      if (file.addedAt case final added?)
        (
          strings.dateAdded,
          strings.dateAndTime(
            formatDay(context, added),
            formatTime(context, added),
          ),
        ),
      if (file.sceneName case final scene?) (strings.sceneName, scene),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Semantics(
            header: true,
            child: Text(
              strings.fileDetails,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: FactList(facts),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(strings.closeSheet),
            ),
          ),
        ),
      ],
    );
  }
}

library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';

List<(String, String)> episodeFileFacts(
  BuildContext context,
  SonarrLocalizations strings,
  MediaFile file,
) {
  final video = [
    ?file.video,
    if (file.videoBitDepth case final depth?) strings.bitDepth(depth),
    ?file.dynamicRange,
  ];
  return [
    (strings.pathReadOnly, file.path),
    if (file.relativePath case final relative? when relative != file.path)
      (strings.columnPath, relative),
    if (file.size > 0) (strings.size, formatBytes(context, file.size)),
    if (file.quality case final quality?) ...[
      (strings.quality, quality.name),
      (
        strings.cutoffStatus,
        file.qualityCutoffNotMet ? strings.cutoffNotMet : strings.cutoffMet,
      ),
    ],
    if (file.languages.isNotEmpty)
      (
        strings.languages,
        file.languages
            .map((language) => language.name)
            .join(strings.listSeparator),
      ),
    if (video.isNotEmpty) (strings.video, video.join(strings.listSeparator)),
    if (file.audio case final audio?) (strings.audio, audio),
    if (file.audioLanguages case final languages?)
      (strings.audioLanguages, languages),
    if (file.subtitles case final subtitles?) (strings.subtitles, subtitles),
    if (file.mediaRunTime case final runTime?) (strings.runTime, runTime),
    if (file.releaseGroup case final group?) (strings.releaseGroup, group),
    if (file.sceneName case final scene?) (strings.sceneName, scene),
    if (file.customFormats.isNotEmpty)
      (strings.customFormats, file.customFormats.join(strings.listSeparator)),
    if (file.customFormatScore case final score?)
      (strings.customFormatScore, '$score'),
    if (file.flags.isNotEmpty)
      (
        strings.indexerFlags,
        [
          for (final flag in ReleaseFlag.values)
            if (file.flags.contains(flag)) releaseFlagName(context, flag),
        ].join(strings.listSeparator),
      ),
    if (file.addedAt case final added?)
      (
        strings.dateAdded,
        strings.dateAndTime(
          formatDay(context, added),
          formatTime(context, added),
        ),
      ),
  ];
}

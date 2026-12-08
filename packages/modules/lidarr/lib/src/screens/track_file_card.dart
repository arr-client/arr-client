library;

import 'package:core/core.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';
import 'labels.dart';

class TrackFileCard extends StatelessWidget {
  const TrackFileCard({
    required this.track,
    required this.file,
    required this.onChangeQuality,
    required this.onDelete,
    super.key,
  });

  final Track track;

  final MediaFile file;

  final VoidCallback? onChangeQuality;

  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final strings = LidarrLocalizations.of(context);
    final theme = Theme.of(context);
    final title = trackTitle(strings, track);
    return Card(
      semanticContainer: false,
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (file.quality != null) ...[
              FileCutoff(met: !file.qualityCutoffNotMet),
              const SizedBox(height: 8),
            ],
            FactList(trackFileFacts(context, strings, file)),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Semantics(
                  button: true,
                  enabled: onChangeQuality != null,
                  label: strings.changeQualityOf(title),
                  excludeSemantics: true,
                  onTap: onChangeQuality,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(strings.changeQuality),
                    onPressed: onChangeQuality,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  color: theme.colorScheme.error,
                  tooltip: strings.deleteFileOf(title),
                  onPressed: onDelete,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class FileCutoff extends StatelessWidget {
  const FileCutoff({required this.met, super.key});

  final bool met;

  @override
  Widget build(BuildContext context) {
    final strings = LidarrLocalizations.of(context);
    final state = met ? ItemState.downloaded : ItemState.needsAttention;
    return StateChip(
      tone: state.tone(context),
      icon: state.stateIcon,
      text: met ? strings.cutoffMet : strings.cutoffNotMet,
    );
  }
}

List<(String, String)> trackFileFacts(
  BuildContext context,
  LidarrLocalizations strings,
  MediaFile file,
) => [
  if (file.quality case final quality?) (strings.qualityFact, quality.name),
  if (file.audioCodec case final codec?) (strings.codecFact, codec),
  if (file.audioBitRate case final rate?) (strings.bitRateFact, rate),
  if (file.audioSampleRate case final rate?) (strings.sampleRateFact, rate),
  if (file.audioBitDepth case final depth?) (strings.bitDepthFact, depth),
  if (file.audioChannels case final channels?)
    (
      strings.channelsFact,
      NumberFormat('0.0', strings.localeName).format(channels),
    ),
  if (file.size > 0) (strings.sizeFact, formatBytes(context, file.size)),
  if (file.addedAt case final added?)
    (
      strings.addedFact,
      strings.dateAndTime(
        formatDay(context, added),
        formatTime(context, added),
      ),
    ),
  if (file.releaseGroup case final group?) (strings.releaseGroupFact, group),
  if (file.sceneName case final scene?) (strings.sceneNameFact, scene),
  (strings.path, file.path),
];

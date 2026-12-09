library;

import 'package:core/core.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/readarr_localizations.dart';
import 'labels.dart';

class BookFileCard extends StatelessWidget {
  const BookFileCard({
    required this.file,
    required this.onQuality,
    required this.onDelete,
    super.key,
  });

  final MediaFile file;

  final void Function(MediaFile file)? onQuality;

  final void Function(MediaFile file)? onDelete;

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    final quality = onQuality;
    final delete = onDelete;
    final name = fileName(file.path);
    return Card(
      semanticContainer: false,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (file.quality != null) ...[
              FileCutoff(met: !file.qualityCutoffNotMet),
              const SizedBox(height: 8),
            ],
            FactList(bookFileFacts(context, strings, file)),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.high_quality_outlined),
                  tooltip: strings.changeQualityOf(name),
                  onPressed: quality == null ? null : () => quality(file),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  color: Theme.of(context).colorScheme.error,
                  tooltip: strings.deleteFileOf(name),
                  onPressed: delete == null ? null : () => delete(file),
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
    final strings = ReadarrLocalizations.of(context);
    final state = met ? ItemState.downloaded : ItemState.needsAttention;
    return StateChip(
      tone: state.tone(context),
      icon: state.stateIcon,
      text: met ? strings.cutoffMet : strings.cutoffNotMet,
    );
  }
}

List<(String, String)> bookFileFacts(
  BuildContext context,
  ReadarrLocalizations strings,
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
  (strings.path, file.path),
];

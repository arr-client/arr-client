import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';

class TracksOnDisk extends StatelessWidget {
  const TracksOnDisk({required this.files, required this.tracks, super.key});

  final int files;

  final int tracks;

  @override
  Widget build(BuildContext context) {
    if (tracks <= 0) return const SizedBox.shrink();
    final strings = LidarrLocalizations.of(context);
    final onDisk = files.clamp(0, tracks);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(strings.tracksOnDiskSentence(onDisk, tracks)),
          const SizedBox(height: 4),
          TracksBar(files: files, tracks: tracks),
        ],
      ),
    );
  }
}

class TracksBar extends StatelessWidget {
  const TracksBar({
    required this.files,
    required this.tracks,
    this.height = 6,
    super.key,
  });

  final int files;

  final int tracks;

  final double height;

  @override
  Widget build(BuildContext context) {
    if (tracks <= 0) return const SizedBox.shrink();
    final onDisk = files.clamp(0, tracks);
    final tone = (onDisk >= tracks ? ItemState.downloaded : ItemState.partial)
        .tone(context);
    return ExcludeSemantics(
      child: LinearProgressIndicator(
        value: onDisk / tracks,
        color: tone.accent,
        backgroundColor: tone.container,
        minHeight: height,
        borderRadius: BorderRadius.circular(height / 2),
      ),
    );
  }
}

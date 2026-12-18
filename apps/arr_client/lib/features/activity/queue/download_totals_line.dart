import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import 'download_totals.dart';

class DownloadTotalsLine extends StatelessWidget {
  const DownloadTotalsLine({
    required this.totals,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    super.key,
  });

  final DownloadTotals totals;

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    if (totals.isEmpty) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    final attention = totals.failing
        ? ItemState.missing
        : ItemState.needsAttention;
    final firstDone = totals.firstDone;
    final amounts = [
      if (totals.downloading > 0 && totals.speed != null)
        strings.downloadTotalsSpeed(formatSpeed(context, totals.speed!)),
      if (totals.downloading > 0 && firstDone != null)
        firstDone < const Duration(minutes: 1)
            ? strings.downloadTotalsFirstDoneSoon
            : strings.downloadTotalsFirstDone(
                formatDuration(context, firstDone),
              ),
    ];
    return Padding(
      padding: padding,
      child: Wrap(
        spacing: 12,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (totals.downloading > 0)
            Semantics(
              liveRegion: true,
              child: StateChip(
                tone: ItemState.downloading.tone(context),
                icon: ItemState.downloading.stateIcon,
                text: strings.downloadTotalsDownloading(totals.downloading),
              ),
            ),
          if (amounts.isNotEmpty) Text(amounts.join(' · ')),
          if (totals.attention > 0)
            Semantics(
              liveRegion: true,
              child: StateChip(
                tone: attention.tone(context),
                icon: attention.stateIcon,
                text: strings.downloadTotalsAttention(totals.attention),
              ),
            ),
        ],
      ),
    );
  }
}

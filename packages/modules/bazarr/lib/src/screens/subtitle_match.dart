library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';

const scoreScaleMin = 0;

const scoreScaleMax = 100;

const goodMatchMin = 80;

const fairMatchMin = 60;

enum MatchBand { good, fair, weak }

int? matchPercent(double score) {
  if (!score.isFinite || score < scoreScaleMin || score > scoreScaleMax) {
    return null;
  }
  return score.round();
}

MatchBand? matchBandOf(double score) {
  final percent = matchPercent(score);
  if (percent == null) return null;
  if (percent >= goodMatchMin) return MatchBand.good;
  if (percent >= fairMatchMin) return MatchBand.fair;
  return MatchBand.weak;
}

List<SubtitleCandidate> bestMatchFirst(List<SubtitleCandidate> candidates) {
  final indexed = candidates.indexed.toList()
    ..sort((a, b) {
      final first = matchPercent(a.$2.score);
      final second = matchPercent(b.$2.score);
      if (first == null && second == null) return a.$1.compareTo(b.$1);
      if (first == null) return 1;
      if (second == null) return -1;
      final byScore = b.$2.score.compareTo(a.$2.score);
      return byScore != 0 ? byScore : a.$1.compareTo(b.$1);
    });
  return [for (final (_, candidate) in indexed) candidate];
}

const videoNameLongest = 120;

const alsoLinesShown = 2;

String? videoFileName(String? path) {
  if (path == null) return null;
  final name = path.split(RegExp(r'[/\\]')).last.trim();
  final runes = name.runes.toList();
  if (runes.length <= videoNameLongest) return serverText(name);
  final tail = (videoNameLongest - 1) ~/ 2;
  final head = videoNameLongest - 1 - tail;
  return serverText(
    '${String.fromCharCodes(runes.take(head))}…'
    '${String.fromCharCodes(runes.skip(runes.length - tail))}',
  );
}

extension MatchLook on MatchBand {
  String word(BazarrLocalizations strings) => switch (this) {
    MatchBand.good => strings.matchGood,
    MatchBand.fair => strings.matchFair,
    MatchBand.weak => strings.matchWeak,
  };

  IconData get icon => switch (this) {
    MatchBand.good => Icons.check_circle,
    MatchBand.fair => Icons.warning_amber,
    MatchBand.weak => Icons.error_outline,
  };

  StateTone tone(BuildContext context) {
    final colors = ItemStateColors.ofContext(context);
    return switch (this) {
      MatchBand.good => colors.downloaded,
      MatchBand.fair => colors.needsAttention,
      MatchBand.weak => colors.missing,
    };
  }
}

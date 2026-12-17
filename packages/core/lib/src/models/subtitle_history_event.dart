import 'subtitle_blacklist_source.dart';
import 'subtitle_language.dart';
import 'subtitle_media.dart';

enum SubtitleAction {
  deleted(0),
  downloaded(1),
  manuallyDownloaded(2),
  upgraded(3),
  uploaded(4),
  synchronized(5),
  translated(6),
  other(-1);

  const SubtitleAction(this.wire);

  final int wire;

  static SubtitleAction fromWire(Object? value) => values.firstWhere(
    (action) => action.wire == value && action != other,
    orElse: () => other,
  );
}

final class SubtitleHistoryEvent {
  const SubtitleHistoryEvent({
    required this.whenText,
    required this.mediaRef,
    required this.title,
    required this.language,
    required this.action,
    this.provider,
    this.score,
    this.kind = SubtitleAction.other,
    this.blacklisted = false,
    this.upgradable = false,
    this.blacklistSource,
    this.when,
  });

  final String whenText;

  final SubtitleMedia mediaRef;

  final String title;

  final SubtitleLanguage language;

  final String? provider;

  final String action;

  final String? score;

  final SubtitleAction kind;

  final bool blacklisted;

  final bool upgradable;

  final SubtitleBlacklistSource? blacklistSource;

  final DateTime? when;
}

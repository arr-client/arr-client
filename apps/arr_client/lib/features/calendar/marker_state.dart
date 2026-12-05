library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';

enum MarkerState {
  missing,

  downloading,

  downloaded,

  onAir,

  unaired,

  other;

  static MarkerState of(ItemState state) => switch (state) {
    ItemState.missing || ItemState.needsAttention => missing,
    ItemState.downloading => downloading,
    ItemState.downloaded => downloaded,
    ItemState.unreleased => unaired,
    ItemState.partial || ItemState.unmonitored => other,
  };

  static MarkerState ofEvent(CalendarEvent event, DateTime? now) {
    final status = now == null ? null : event.status(now);
    return switch (status) {
      null => of(event.state),
      CalendarStatus.downloaded => downloaded,
      CalendarStatus.downloading => downloading,
      CalendarStatus.onAir => onAir,
      CalendarStatus.missing => missing,
      CalendarStatus.unaired => unaired,
      CalendarStatus.unmonitored => other,
    };
  }

  IconData get icon => switch (this) {
    missing => Icons.error_outline,
    downloading => Icons.downloading,
    downloaded => Icons.check_circle,
    onAir => Icons.live_tv,
    unaired => Icons.schedule,
    other => Icons.remove_circle_outline,
  };

  String label(AppLocalizations strings, int count) => switch (this) {
    missing => strings.calendarStatMissing(count),
    downloading => strings.calendarStatDownloading(count),
    downloaded => strings.calendarStatDownloaded(count),
    onAir => strings.calendarStatOnAir(count),
    unaired => strings.calendarStatUnaired(count),
    other => strings.calendarStatOther(count),
  };

  Color color(ThemeData theme) {
    final colors = theme.extension<ItemStateColors>() ?? ItemStateColors.light;
    return switch (this) {
      missing => colors.missing.accent,
      downloaded => colors.downloaded.accent,
      downloading => colors.downloading.accent,
      onAir => colors.onAir.accent,
      unaired => colors.unreleased.accent,
      other => colors.unmonitored.accent,
    };
  }
}

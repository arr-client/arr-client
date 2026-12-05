/// How a release of the calendar is marked by its state: one shape, one letter
/// and one colour for each. The colours are defined here and nowhere else, so
/// that the shared state colours can replace them in one place.
library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';

/// What a marker says about a release, a coarser view of its [ItemState].
enum MarkerState {
  /// Wanted, released and absent, or blocked.
  missing,

  /// Downloading.
  downloading,

  /// All wanted files are present.
  downloaded,

  /// Not released yet.
  unaired,

  /// Not monitored or partly present: neither wanted nor done.
  other;

  /// The marker of an item's state.
  static MarkerState of(ItemState state) => switch (state) {
    ItemState.missing || ItemState.needsAttention => missing,
    ItemState.downloading => downloading,
    ItemState.downloaded => downloaded,
    ItemState.unreleased => unaired,
    ItemState.partial || ItemState.unmonitored => other,
  };

  /// The shape tells the states apart where the colour cannot.
  IconData get icon => switch (this) {
    missing => Icons.error_outline,
    downloading => Icons.downloading,
    downloaded => Icons.check_circle,
    unaired => Icons.schedule,
    other => Icons.remove_circle_outline,
  };

  /// A word for the state, as the counts of a day are read out.
  String label(AppLocalizations strings, int count) => switch (this) {
    missing => strings.calendarStatMissing(count),
    downloading => strings.calendarStatDownloading(count),
    downloaded => strings.calendarStatDownloaded(count),
    unaired => strings.calendarStatUnaired(count),
    other => strings.calendarStatOther(count),
  };

  /// A colour that holds 3:1 against the surfaces of both themes.
  Color color(ThemeData theme) {
    final dark = theme.brightness == Brightness.dark;
    return switch (this) {
      missing => dark ? const Color(0xFFEF9A9A) : const Color(0xFFC62828),
      downloaded => dark ? const Color(0xFFA5D6A7) : const Color(0xFF2E7D32),
      downloading => dark ? const Color(0xFFCE93D8) : const Color(0xFF7B1FA2),
      unaired => dark ? const Color(0xFF90CAF9) : const Color(0xFF1565C0),
      other => theme.colorScheme.onSurfaceVariant,
    };
  }
}

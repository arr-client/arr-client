import 'calendar_date_kind.dart';
import 'item_ref.dart';
import 'item_state.dart';
import 'media_image.dart';

/// A dated release.
final class CalendarEvent {
  /// Creates a [CalendarEvent].
  const CalendarEvent({
    required this.itemRef,
    required this.title,
    required this.date,
    required this.dateKind,
    required this.state,
    this.groupTitle,
    this.images = const [],
  });

  /// The item released.
  final ItemRef itemRef;

  /// Title to show.
  final String title;

  /// When.
  final DateTime date;

  /// What the date marks.
  final CalendarDateKind dateKind;

  /// The item's state.
  final ItemState state;

  /// What the item belongs to that a guide has a row for, such as the series of
  /// an episode; null for an item that stands alone.
  final String? groupTitle;
  final List<MediaImage> images;
}

import 'calendar_date_kind.dart';
import 'item_ref.dart';
import 'item_state.dart';
import 'media_image.dart';

final class CalendarEvent {
  const CalendarEvent({
    required this.itemRef,
    required this.title,
    required this.date,
    required this.dateKind,
    required this.state,
    this.groupTitle,
    this.images = const [],
  });

  final ItemRef itemRef;

  final String title;

  final DateTime date;

  final CalendarDateKind dateKind;

  final ItemState state;

  final String? groupTitle;
  final List<MediaImage> images;
}

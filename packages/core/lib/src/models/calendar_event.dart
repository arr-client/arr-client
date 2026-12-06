import 'calendar_date_kind.dart';
import 'calendar_status.dart';
import 'episode_slot.dart';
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
    this.slot,
    this.tagIds,
  });

  final ItemRef itemRef;

  final String title;

  final DateTime date;

  final CalendarDateKind dateKind;

  final ItemState state;

  final String? groupTitle;
  final List<MediaImage> images;

  final EpisodeSlot? slot;

  final Set<int>? tagIds;

  CalendarStatus? status(DateTime now) => slot?.status(date, now);
}

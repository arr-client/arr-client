library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../calendar/calendar_data.dart';
import '../../calendar/calendar_range.dart';
import '../../calendar/service_answer.dart';

typedef WeekKey = ({DateTime from, DateTime to, String instanceId});

WeekKey weekKeyOf(DateTime today, int firstWeekday, String instanceId) {
  final week = weekRange(today, firstWeekday);
  return (from: week.from, to: week.to, instanceId: instanceId);
}

final weekEventsProvider = NotifierProvider.autoDispose
    .family<
      CalendarReadNotifier<CalendarEvent>,
      ServiceAnswers<CalendarEvent>?,
      WeekKey
    >(_Week.new);

class _Week extends CalendarReadNotifier<CalendarEvent> {
  _Week(this.key);

  final WeekKey key;

  @override
  bool asks(ActiveInstance active) => active.instance.id == key.instanceId;

  @override
  ServiceResult<List<CalendarEvent>> read(CalendarProvider provider) =>
      provider.events(key.from, key.to, unmonitored: true);
}

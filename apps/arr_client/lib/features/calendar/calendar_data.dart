library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'calendar_options_data.dart';
import 'service_answer.dart';
import 'service_read_notifier.dart';
import 'today.dart';

typedef DateRange = ({DateTime from, DateTime to});

final calendarEventsProvider = NotifierProvider.autoDispose
    .family<
      CalendarReadNotifier<CalendarEvent>,
      ServiceAnswers<CalendarEvent>?,
      DateRange
    >(_EventsNotifier.new);

final agendaDaysProvider = NotifierProvider.autoDispose<AgendaDays, int>(
  AgendaDays.new,
);

final agendaEventsProvider = NotifierProvider.autoDispose
    .family<
      CalendarReadNotifier<CalendarEvent>,
      ServiceAnswers<CalendarEvent>?,
      DateTime
    >(_AgendaNotifier.new);

final importedOnProvider = NotifierProvider.autoDispose
    .family<
      CalendarReadNotifier<ImportedItem>,
      ServiceAnswers<ImportedItem>?,
      DateTime
    >(_ImportsNotifier.new);

final calendarRefreshProvider = NotifierProvider<CalendarRefresh, int>(
  CalendarRefresh.new,
);

class CalendarRefresh extends Notifier<int> {
  @override
  int build() => 0;

  void request() => state++;
}

class AgendaDays extends Notifier<int> {
  static const _step = 30;

  @override
  int build() => _step;

  void extend() => state += _step;
}

class _AgendaNotifier extends CalendarReadNotifier<CalendarEvent> {
  _AgendaNotifier(this.from);

  final DateTime from;

  @override
  ServiceAnswers<CalendarEvent>? build() {
    ref.listen(agendaDaysProvider, (_, _) => unawaited(reload()));
    ref.listen(
      calendarOptionsProvider.select((options) => options.showUnmonitored),
      (_, _) => unawaited(reload()),
    );
    return super.build();
  }

  @override
  ServiceResult<List<CalendarEvent>> read(CalendarProvider provider) =>
      provider.events(
        from,
        addDays(from, ref.read(agendaDaysProvider)),
        unmonitored: ref.read(calendarOptionsProvider).showUnmonitored,
      );
}

class _EventsNotifier extends CalendarReadNotifier<CalendarEvent> {
  _EventsNotifier(this.range);

  final DateRange range;

  @override
  ServiceAnswers<CalendarEvent>? build() {
    ref.listen(
      calendarOptionsProvider.select((options) => options.showUnmonitored),
      (_, _) => unawaited(reload()),
    );
    return super.build();
  }

  @override
  ServiceResult<List<CalendarEvent>> read(CalendarProvider provider) =>
      provider.events(
        range.from,
        range.to,
        unmonitored: ref.read(calendarOptionsProvider).showUnmonitored,
      );
}

class _ImportsNotifier extends CalendarReadNotifier<ImportedItem> {
  _ImportsNotifier(this.day);

  final DateTime day;

  @override
  ServiceResult<List<ImportedItem>> read(CalendarProvider provider) =>
      provider.importedOn(day);
}

abstract class CalendarReadNotifier<T>
    extends ServiceReadNotifier<CalendarProvider, T> {
  @override
  CapabilityKind<CalendarProvider> get kind => CapabilityKind.calendar;
}

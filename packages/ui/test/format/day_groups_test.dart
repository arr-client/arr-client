import 'package:flutter_test/flutter_test.dart';
import 'package:ui/ui.dart';

List<String> _shape(List<DayEntry<DateTime>> entries) => [
  for (final entry in entries)
    switch (entry) {
      DayStart(:final day, :final count, :final flagged) =>
        '${day == null ? 'none' : '${day.month}-${day.day}'} x$count !$flagged',
      DayRow(:final item) => '${item.hour}:${item.minute}',
    },
];

DateTime _plus13(DateTime instant) {
  final shifted = instant.toUtc().add(const Duration(hours: 13));
  return DateTime(shifted.year, shifted.month, shifted.day);
}

DateTime _newYork(DateTime instant) {
  final utc = instant.toUtc();
  final springForward = DateTime.utc(2026, 3, 8, 7);
  final offset = utc.isBefore(springForward) ? -5 : -4;
  final shifted = utc.add(Duration(hours: offset));
  return DateTime(shifted.year, shifted.month, shifted.day);
}

void main() {
  List<DayEntry<DateTime>> group(
    List<DateTime> dates, {
    bool Function(DateTime)? flagged,
    DateTime Function(DateTime)? dayOf,
  }) => dayEntries<DateTime>(
    dates,
    dateOf: (date) => date,
    flagged: flagged,
    dayOf: dayOf ?? localDayOf,
  );

  test('an empty list has no heading', () {
    expect(group(const []), isEmpty);
  });

  test('one day gets one heading with its count', () {
    final entries = group([
      DateTime(2026, 12, 17, 14),
      DateTime(2026, 12, 17, 9),
      DateTime(2026, 12, 17, 1),
    ]);

    expect(_shape(entries), ['12-17 x3 !0', '14:0', '9:0', '1:0']);
  });

  test(
    'an event a minute either side of local midnight changes the heading',
    () {
      final entries = group([
        DateTime(2026, 12, 17, 0, 1),
        DateTime(2026, 12, 16, 23, 59),
      ]);

      expect(_shape(entries), ['12-17 x1 !0', '0:1', '12-16 x1 !0', '23:59']);
    },
  );

  test('flagged events are counted per day', () {
    final entries = group([
      DateTime(2026, 12, 17, 14),
      DateTime(2026, 12, 17, 13),
      DateTime(2026, 12, 16, 22),
    ], flagged: (date) => date.hour != 13);

    expect(_shape(entries), [
      '12-17 x2 !1',
      '14:0',
      '13:0',
      '12-16 x1 !1',
      '22:0',
    ]);
  });

  test('a time zone ahead of UTC moves the midnight', () {
    final entries = group([
      DateTime.utc(2026, 12, 17, 11, 30),
      DateTime.utc(2026, 12, 17, 10, 30),
    ], dayOf: _plus13);

    expect(_shape(entries), ['12-18 x1 !0', '11:30', '12-17 x1 !0', '10:30']);
  });

  test('the same instants stay in one day in UTC', () {
    final entries = group([
      DateTime.utc(2026, 12, 17, 11, 30),
      DateTime.utc(2026, 12, 17, 10, 30),
    ], dayOf: (instant) => DateTime(instant.year, instant.month, instant.day));

    expect(_shape(entries), ['12-17 x2 !0', '11:30', '10:30']);
  });

  test('a clock change keeps a day of 23 hours as one day', () {
    final entries = group([
      DateTime.utc(2026, 3, 9, 4, 1),
      DateTime.utc(2026, 3, 9, 3, 59),
      DateTime.utc(2026, 3, 8, 7, 1),
      DateTime.utc(2026, 3, 8, 6, 59),
      DateTime.utc(2026, 3, 8, 5, 1),
      DateTime.utc(2026, 3, 8, 4, 59),
    ], dayOf: _newYork);

    expect(_shape(entries), [
      '3-9 x1 !0',
      '4:1',
      '3-8 x4 !0',
      '3:59',
      '7:1',
      '6:59',
      '5:1',
      '3-7 x1 !0',
      '4:59',
    ]);
  });

  test('older events loaded later join the heading at the seam', () {
    final first = [DateTime(2026, 12, 17, 9), DateTime(2026, 12, 16, 23)];
    final more = [...first, DateTime(2026, 12, 16, 22), DateTime(2026, 12, 15)];

    expect(_shape(group(first)).where((line) => line.contains('x')).toList(), [
      '12-17 x1 !0',
      '12-16 x1 !0',
    ]);
    expect(_shape(group(more)).where((line) => line.contains('x')).toList(), [
      '12-17 x1 !0',
      '12-16 x2 !0',
      '12-15 x1 !0',
    ]);
  });

  test('a filter that keeps fewer events recounts the days', () {
    final all = [
      DateTime(2026, 12, 17, 14),
      DateTime(2026, 12, 17, 13),
      DateTime(2026, 12, 16, 22),
    ];
    final kept = all.where((date) => date.day == 16).toList();

    expect(_shape(group(kept)), ['12-16 x1 !0', '22:0']);
  });

  test('events without a date group together under no day', () {
    final entries = dayEntries<DateTime?>([
      DateTime(2026, 12, 17, 9),
      null,
      null,
      DateTime(2026, 12, 16, 9),
    ], dateOf: (date) => date);

    expect(
      [
        for (final entry in entries)
          if (entry case DayStart(:final day, :final count)) (day?.day, count),
      ],
      [(17, 1), (null, 2), (16, 1)],
    );
  });
}

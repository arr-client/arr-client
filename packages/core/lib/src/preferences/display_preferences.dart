enum TimeFormat { system, twelveHour, twentyFourHour }

enum FirstWeekday {
  system,
  monday,
  sunday,
  saturday;

  int? get materialIndex => switch (this) {
    FirstWeekday.system => null,
    FirstWeekday.monday => DateTime.monday % 7,
    FirstWeekday.sunday => DateTime.sunday % 7,
    FirstWeekday.saturday => DateTime.saturday,
  };
}

final class DisplayPreferences {
  const DisplayPreferences({
    this.relativeDates = true,
    this.timeFormat = TimeFormat.system,
    this.firstWeekday = FirstWeekday.system,
  });

  final bool relativeDates;

  final TimeFormat timeFormat;

  final FirstWeekday firstWeekday;

  @override
  bool operator ==(Object other) =>
      other is DisplayPreferences &&
      other.relativeDates == relativeDates &&
      other.timeFormat == timeFormat &&
      other.firstWeekday == firstWeekday;

  @override
  int get hashCode => Object.hash(relativeDates, timeFormat, firstWeekday);
}

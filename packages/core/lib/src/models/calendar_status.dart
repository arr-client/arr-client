enum CalendarStatus {
  downloaded,

  downloading,

  unmonitored,

  onAir,

  missing,

  unaired;

  static CalendarStatus resolve({
    required bool hasFile,
    required bool downloading,
    required bool monitored,
    required DateTime start,
    required Duration runtime,
    required DateTime now,
  }) {
    if (hasFile) return downloaded;
    if (downloading) return CalendarStatus.downloading;
    if (!monitored) return unmonitored;
    final end = start.add(runtime);
    if (now.isAfter(start) && now.isBefore(end)) return onAir;
    if (end.isBefore(now)) return missing;
    return unaired;
  }
}

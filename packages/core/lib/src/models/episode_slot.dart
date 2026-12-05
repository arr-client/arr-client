import 'package:flutter/foundation.dart';

import 'calendar_marker.dart';
import 'calendar_status.dart';

@immutable
final class EpisodeSlot {
  const EpisodeSlot({
    required this.hasFile,
    required this.downloading,
    required this.monitored,
    required this.runtime,
    this.markers = const {},
    this.tagIds = const {},
    this.seriesId,
    this.daily = false,
  });

  final bool hasFile;

  final bool downloading;

  final bool monitored;

  final Duration runtime;

  final Set<CalendarMarker> markers;

  final Set<int> tagIds;

  final int? seriesId;

  final bool daily;

  bool get isPremiere => markers.any((marker) => marker.isPremiere);

  CalendarStatus status(DateTime start, DateTime now) => CalendarStatus.resolve(
    hasFile: hasFile,
    downloading: downloading,
    monitored: monitored,
    start: start,
    runtime: runtime,
    now: now,
  );
}

import 'package:flutter/foundation.dart';

import '../preferences/instance_option_id.dart';

@immutable
final class CalendarOptions {
  const CalendarOptions({
    this.showUnmonitored = false,
    this.collapse = false,
    this.showEpisodeInformation = true,
    this.premieresOnly = false,
    this.showNotInLibrary = false,
    this.tags = const {},
  });

  final bool showUnmonitored;

  final bool collapse;

  final bool showEpisodeInformation;

  final bool premieresOnly;

  final bool showNotInLibrary;

  final Set<InstanceOptionId> tags;

  CalendarOptions copyWith({
    bool? showUnmonitored,
    bool? collapse,
    bool? showEpisodeInformation,
    bool? premieresOnly,
    bool? showNotInLibrary,
    Set<InstanceOptionId>? tags,
  }) => CalendarOptions(
    showUnmonitored: showUnmonitored ?? this.showUnmonitored,
    collapse: collapse ?? this.collapse,
    showEpisodeInformation:
        showEpisodeInformation ?? this.showEpisodeInformation,
    premieresOnly: premieresOnly ?? this.premieresOnly,
    showNotInLibrary: showNotInLibrary ?? this.showNotInLibrary,
    tags: tags ?? this.tags,
  );

  Map<String, Object?> toJson() => {
    'showUnmonitored': showUnmonitored,
    'collapse': collapse,
    'showEpisodeInformation': showEpisodeInformation,
    'premieresOnly': premieresOnly,
    'showNotInLibrary': showNotInLibrary,
    'calendarTags': [
      for (final id in tags) [id.instanceId, id.optionId],
    ],
  };

  static CalendarOptions fromJson(Map<String, Object?> json) {
    bool flag(String key, bool fallback) {
      final value = json[key];
      return value is bool ? value : fallback;
    }

    final tags = json['calendarTags'];
    return CalendarOptions(
      showUnmonitored: flag('showUnmonitored', false),
      collapse: flag('collapse', false),
      showEpisodeInformation: flag('showEpisodeInformation', true),
      premieresOnly: flag('premieresOnly', false),
      showNotInLibrary: flag('showNotInLibrary', false),
      tags: {
        if (tags is List<Object?>)
          for (final entry in tags)
            if (entry case [final String instanceId, final int optionId])
              InstanceOptionId(instanceId, optionId),
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CalendarOptions &&
      other.showUnmonitored == showUnmonitored &&
      other.collapse == collapse &&
      other.showEpisodeInformation == showEpisodeInformation &&
      other.premieresOnly == premieresOnly &&
      other.showNotInLibrary == showNotInLibrary &&
      setEquals(other.tags, tags);

  @override
  int get hashCode => Object.hash(
    showUnmonitored,
    collapse,
    showEpisodeInformation,
    premieresOnly,
    showNotInLibrary,
    Object.hashAllUnordered(tags),
  );
}

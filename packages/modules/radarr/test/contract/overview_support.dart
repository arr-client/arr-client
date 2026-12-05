import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/radarr_module.dart';

import 'library_support.dart';

extension OverviewHarness on Harness {
  CalendarProvider get calendar =>
      RadarrModule().capability<CalendarProvider>(context) ??
      (throw TestFailure('Radarr has no CalendarProvider'));

  WantedProvider get wanted =>
      RadarrModule().capability<WantedProvider>(context) ??
      (throw TestFailure('Radarr has no WantedProvider'));

  HealthProvider get health =>
      RadarrModule().capability<HealthProvider>(context) ??
      (throw TestFailure('Radarr has no HealthProvider'));

  void serve(String path, Object? body) =>
      server.answers['api/v3/$path'] = jsonAnswer(body);

  List<ServiceRequest> asked(String path) => [
    for (final request in server.requests)
      if (request.path == 'api/v3/$path') request,
  ];

  void enqueue(int id, [Map<String, Object?> changes = const {}]) =>
      server.queue = [
        {...FakeRadarr.recordedQueue().first, 'movieId': id, ...changes},
      ];
}

Map<String, Object?> object(String name) =>
    fixture(name)! as Map<String, Object?>;

library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../calendar/calendar_data.dart';
import '../calendar/service_answer.dart';
import '../calendar/today.dart';
import 'home_data.dart';

Map<String, ServiceFailure> homeReadFailures(
  WidgetRef ref,
  List<Instance> instances,
) {
  final today = ref.watch(todayProvider);
  final upcoming = ref.watch(calendarEventsProvider(upcomingRange(today)));
  final added = ref.watch(recentlyAddedProvider);
  ServiceFailure? failureOf<T>(ServiceAnswers<T>? answers, String id) =>
      answers?.where((answer) => answer.instanceId == id).firstOrNull?.failure;
  return {
    for (final instance in instances)
      instance.id:
          ?(failureOf(upcoming, instance.id) ?? failureOf(added, instance.id)),
  };
}

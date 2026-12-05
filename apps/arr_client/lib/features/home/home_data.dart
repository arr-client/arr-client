library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../calendar/calendar_data.dart';
import '../calendar/service_answer.dart';
import '../calendar/service_read_notifier.dart';
import '../calendar/today.dart';

const upcomingDays = 30;

DateRange upcomingRange(DateTime today) =>
    (from: today, to: addDays(today, upcomingDays));

final recentlyAddedProvider =
    NotifierProvider.autoDispose<
      CalendarReadNotifier<ImportedItem>,
      ServiceAnswers<ImportedItem>?
    >(_RecentlyAdded.new);

final healthProvider =
    NotifierProvider.autoDispose<
      ServiceReadNotifier<HealthProvider, HealthIssue>,
      ServiceAnswers<HealthIssue>?
    >(_Health.new);

final diskSpaceProvider =
    NotifierProvider.autoDispose<
      ServiceReadNotifier<HealthProvider, DiskSpace>,
      ServiceAnswers<DiskSpace>?
    >(_DiskSpace.new);

class _RecentlyAdded extends CalendarReadNotifier<ImportedItem> {
  @override
  ServiceResult<List<ImportedItem>> read(CalendarProvider provider) =>
      provider.recentlyAdded();
}

class _Health extends ServiceReadNotifier<HealthProvider, HealthIssue> {
  @override
  CapabilityKind<HealthProvider> get kind => CapabilityKind.health;

  @override
  ServiceResult<List<HealthIssue>> read(HealthProvider provider) =>
      provider.health();
}

class _DiskSpace extends ServiceReadNotifier<HealthProvider, DiskSpace> {
  @override
  CapabilityKind<HealthProvider> get kind => CapabilityKind.health;

  @override
  bool offers(HealthProvider provider) => provider.providesDiskSpace;

  @override
  ServiceResult<List<DiskSpace>> read(HealthProvider provider) =>
      provider.diskSpace();
}

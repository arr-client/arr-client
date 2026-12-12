library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../calendar/service_answer.dart';
import '../calendar/service_read_notifier.dart';

final statusAboutProvider = NotifierProvider.autoDispose
    .family<_Read<SystemStatus>, ServiceAnswers<SystemStatus>?, String>(
      (id) => _Read(id, (reports) async {
        return switch (await reports.systemStatus()) {
          Ok(:final value) => Ok([value]),
          Err(:final error) => Err(error),
        };
      }),
    );

final statusHealthProvider = NotifierProvider.autoDispose
    .family<_Read<HealthIssue>, ServiceAnswers<HealthIssue>?, String>(
      (id) => _Read(id, (reports) => reports.health()),
    );

final statusDiskProvider = NotifierProvider.autoDispose
    .family<_Read<DiskSpace>, ServiceAnswers<DiskSpace>?, String>(
      (id) => _Read(
        id,
        (reports) => reports.diskSpace(),
        (reports) => reports.providesDiskSpace,
      ),
    );

final statusRootsProvider = NotifierProvider.autoDispose
    .family<_Read<RootFolder>, ServiceAnswers<RootFolder>?, String>(
      (id) => _Read(
        id,
        (reports) => reports.rootFolders(),
        (reports) => reports.providesRootFolders,
      ),
    );

final statusTasksProvider = NotifierProvider.autoDispose
    .family<_Read<ServerTask>, ServiceAnswers<ServerTask>?, String>(
      (id) => _Read(
        id,
        (reports) => reports.tasks(),
        (reports) => reports.providesTasks,
      ),
    );

final statusScheduledProvider = NotifierProvider.autoDispose
    .family<_Read<ScheduledTask>, ServiceAnswers<ScheduledTask>?, String>(
      (id) => _Read(
        id,
        (reports) => reports.scheduledTasks(),
        (reports) => reports.providesTasks,
      ),
    );

final statusUpdatesProvider = NotifierProvider.autoDispose
    .family<_Read<ServerUpdate>, ServiceAnswers<ServerUpdate>?, String>(
      (id) => _Read(
        id,
        (reports) => reports.updates(),
        (reports) => reports.providesUpdates,
      ),
    );

class _Read<T> extends ServiceReadNotifier<HealthProvider, T> {
  _Read(this.instanceId, this._read, [this._provides]);

  final String instanceId;
  final ServiceResult<List<T>> Function(SystemReports reports) _read;
  final bool Function(SystemReports reports)? _provides;

  @override
  CapabilityKind<HealthProvider> get kind => CapabilityKind.health;

  @override
  bool asks(ActiveInstance active) => active.instance.id == instanceId;

  @override
  bool offers(HealthProvider provider) =>
      provider is SystemReports && (_provides?.call(provider) ?? true);

  @override
  ServiceResult<List<T>> read(HealthProvider provider) =>
      _read(provider as SystemReports);
}

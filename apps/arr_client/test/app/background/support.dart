/// Notifications and a scheduler that only record, and a server for the engine
/// to read.
library;

import 'dart:async';

import 'package:arr_client/app/background/device_notifications.dart';
import 'package:arr_client/app/background/periodic_check.dart';
import 'package:core/core.dart';

import '../support.dart';

class FakeNotifications implements DeviceNotifications {
  var isAllowed = true;

  /// The payload of the notification that started the app.
  String? launchedBy;

  final channels = <ChannelText>[];
  final shown = <ShownNotification>[];
  var initialized = 0;

  /// What the user answers when asked; without it nothing changes.
  bool? answer;

  /// What asking, reading the permission and opening the system settings throw,
  /// if anything.
  Exception? requestFailure;
  Exception? allowedFailure;
  Exception? settingsFailure;

  /// How often the user was asked, and the system settings opened.
  var requests = 0;
  var settingsOpened = 0;

  void Function(String payload)? _onTap;

  /// Taps a notification while the app runs.
  void tap(String payload) => _onTap!(payload);

  @override
  Future<void> initialize({void Function(String payload)? onTap}) async {
    initialized++;
    _onTap = onTap;
  }

  @override
  Future<String?> launchPayload() async => launchedBy;

  @override
  Future<void> createChannels(List<ChannelText> channels) async => this.channels
    ..clear()
    ..addAll(channels);

  @override
  Future<bool> allowed() async {
    if (allowedFailure case final failure?) throw failure;
    return isAllowed;
  }

  @override
  Future<bool> requestPermission() async {
    requests++;
    if (requestFailure case final failure?) throw failure;
    return isAllowed = answer ?? isAllowed;
  }

  @override
  Future<void> openSettings() async {
    if (settingsFailure case final failure?) throw failure;
    settingsOpened++;
  }

  @override
  Future<void> show(ShownNotification notification) async =>
      shown.add(notification);
}

class FakeCheck implements PeriodicCheck {
  /// Every call, in order.
  final calls = <String>[];

  bool get isScheduled => calls.lastOrNull == 'schedule';

  @override
  Future<void> schedule() async => calls.add('schedule');

  @override
  Future<void> cancel() async => calls.add('cancel');
}

/// What a server reports; the same for every instance.
class FakeReports {
  final events = <HistoryEvent>[];
  final issues = <HealthIssue>[];
  var reads = 0;
  var _id = 0;

  /// A read of the history waits for this.
  Completer<void>? gate;

  void imported(String instanceId, String title, {int item = 7}) {
    _id++;
    events.add(
      HistoryEvent(
        id: _id,
        eventType: HistoryEventType.imported,
        date: DateTime.utc(2001).add(Duration(minutes: _id)),
        sourceTitle: title,
        itemRef: ItemRef(
          instanceId: instanceId,
          kind: MediaKind.movie,
          remoteId: item,
        ),
      ),
    );
  }
}

class _History implements HistoryProvider {
  _History(this.reports);

  final FakeReports reports;

  @override
  ServiceResult<ResultPage<HistoryEvent>> history({
    MediaTarget? target,
    int page = 1,
    bool withEpisodes = false,
  }) async {
    reports.reads++;
    await reports.gate?.future;
    return Ok(
      ResultPage(
        items: reports.events.reversed.toList(),
        page: 1,
        hasMore: false,
      ),
    );
  }

  @override
  ServiceResult<List<HistoryEvent>> eventsSince(DateTime since) async {
    reports.reads++;
    return Ok([
      for (final event in reports.events)
        if (event.date.isAfter(since)) event,
    ]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Health implements HealthProvider {
  _Health(this.reports);

  final FakeReports reports;

  @override
  bool get providesDiskSpace => false;

  @override
  ServiceResult<List<HealthIssue>> health() async {
    reports.reads++;
    return Ok([...reports.issues]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A movie service whose history and health are [reports].
class ReportingModule extends FakeModule {
  ReportingModule(this.reports, {super.library})
    : super(
        'reporting',
        offers: {
          CapabilityKind.library,
          CapabilityKind.queue,
          CapabilityKind.history,
          CapabilityKind.health,
        },
      );

  final FakeReports reports;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (HistoryProvider) => _History(reports),
      const (HealthProvider) => _Health(reports),
      _ => super.capability<T>(context),
    };
    return found as T?;
  }
}

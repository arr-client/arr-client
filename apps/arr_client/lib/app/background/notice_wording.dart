/// The notifications that stand for the engine's notices.
library;

import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../health_wording.dart';
import 'device_notifications.dart';
import 'notification_channel_id.dart';
import 'notification_target.dart';

/// The app's strings in the first of [locales] it has, for where there is no
/// widget to take them from.
AppLocalizations notificationStrings(List<Locale> locales) =>
    lookupAppLocalizations(
      basicLocaleListResolution(locales, AppLocalizations.supportedLocales),
    );

/// The channels as the system's settings name them.
List<ChannelText> channelTexts(AppLocalizations strings) => [
  for (final id in NotificationChannelId.values)
    (
      id: id,
      name: _channelName(strings, id),
      description: switch (id) {
        NotificationChannelId.imported => strings.channelImportedAbout,
        NotificationChannelId.downloadProblem =>
          strings.channelDownloadProblemAbout,
        NotificationChannelId.healthIssue => strings.channelHealthAbout,
        NotificationChannelId.pendingRequest =>
          strings.channelPendingRequestAbout,
        NotificationChannelId.ownRequestUpdate =>
          strings.channelOwnRequestAbout,
        NotificationChannelId.summary => strings.channelSummaryAbout,
      },
    ),
];

String _channelName(AppLocalizations strings, NotificationChannelId id) =>
    switch (id) {
      NotificationChannelId.imported => strings.channelImported,
      NotificationChannelId.downloadProblem => strings.channelDownloadProblem,
      NotificationChannelId.healthIssue => strings.channelHealth,
      NotificationChannelId.pendingRequest => strings.channelPendingRequest,
      NotificationChannelId.ownRequestUpdate => strings.channelOwnRequest,
      NotificationChannelId.summary => strings.channelSummary,
    };

/// How long the title of a requested film or series is waited for.
const _titleWait = Duration(seconds: 10);

/// What of a notification depends on the kind of notice.
typedef _Words = ({
  NotificationChannelId channel,

  /// Tells it from the others of its channel and instance.
  Object key,
  String title,
  String body,
  NotificationPlace place,
  ItemRef? item,
});

/// The notification for [notice] about [instance]. A request names its title
/// only by number, so that is asked of the instance.
Future<ShownNotification> wordNotice(
  Notice notice,
  ActiveInstance instance,
  AppLocalizations strings,
) async {
  final id = instance.instance.id;
  final words = await _words(notice, instance, strings);
  return (
    id: _notificationId([words.channel.name, id, words.key]),
    channel: words.channel,
    channelName: _channelName(strings, words.channel),
    title: words.title,
    body: words.body,
    instanceName: instance.instance.name,
    payload: notificationLocation(id, words.place, item: words.item),
  );
}

Future<_Words> _words(
  Notice notice,
  ActiveInstance instance,
  AppLocalizations strings,
) async {
  switch (notice) {
    case ImportedNotice(:final event):
      return (
        channel: NotificationChannelId.imported,
        key: event.id,
        title: strings.notificationImported,
        body: event.sourceTitle,
        place: event.itemRef == null
            ? NotificationPlace.history
            : NotificationPlace.item,
        item: event.itemRef,
      );
    case DownloadProblemNotice(:final title, :final downloadId):
      return (
        channel: NotificationChannelId.downloadProblem,
        key: downloadId ?? title,
        title: strings.notificationDownloadProblem,
        body: title,
        place: NotificationPlace.queue,
        item: null,
      );
    case HealthNotice(:final issue):
      return (
        channel: NotificationChannelId.healthIssue,
        key: [issue.source, issue.message],
        title: issue.level == HealthLevel.error
            ? strings.notificationHealthError
            : strings.notificationHealthWarning,
        body: healthWordingText(healthWording(strings, issue)),
        place: NotificationPlace.home,
        item: null,
      );
    case PendingRequestNotice(:final request):
      return (
        channel: NotificationChannelId.pendingRequest,
        key: request.id,
        title: strings.notificationPendingRequest,
        body: strings.notificationRequestedBy(
          await _requestTitle(request, instance, strings),
          request.requestedBy.name,
        ),
        place: NotificationPlace.requests,
        item: null,
      );
    case OwnRequestNotice(:final request, :final change):
      return (
        channel: NotificationChannelId.ownRequestUpdate,
        key: request.id,
        title: switch (change) {
          RequestChange.approved => strings.notificationRequestApproved,
          RequestChange.declined => strings.notificationRequestDeclined,
          RequestChange.available => strings.notificationRequestAvailable,
          RequestChange.completed => strings.notificationRequestCompleted,
          RequestChange.partlyAvailable => strings.notificationRequestPartly,
        },
        body: await _requestTitle(request, instance, strings),
        place: NotificationPlace.requests,
        item: null,
      );
    case SummaryNotice(:final count):
      return (
        channel: NotificationChannelId.summary,
        key: '',
        title: strings.notificationSummary(count),
        body: strings.notificationSummaryBody,
        place: NotificationPlace.overview,
        item: null,
      );
  }
}

Future<String> _requestTitle(
  MediaRequest request,
  ActiveInstance instance,
  AppLocalizations strings,
) async {
  try {
    final answer = await instance
        .capability(CapabilityKind.discovery)
        ?.detail(request.titleRef)
        .timeout(_titleWait);
    if (answer case Ok(:final value) when value.title.isNotEmpty) {
      return value.title;
    }
  } catch (_) {
    // The notification matters more than the name.
  }
  return switch (request.titleRef.mediaType) {
    DiscoveryMediaType.movie => strings.notificationAMovie,
    DiscoveryMediaType.series => strings.notificationASeries,
  };
}

/// The same for the same [parts] in every isolate and launch, which
/// `Object.hash` is not (FNV-1a, kept to the 31 bits an Android id has).
int _notificationId(List<Object> parts) {
  var hash = 0x811c9dc5;
  for (final byte in utf8.encode(jsonEncode(parts))) {
    hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
  }
  return hash & 0x7fffffff;
}

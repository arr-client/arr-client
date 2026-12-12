library;

import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../health_wording.dart';
import 'device_notifications.dart';
import 'notification_channel_id.dart';
import 'notification_target.dart';

AppLocalizations notificationStrings(List<Locale> locales) =>
    lookupAppLocalizations(
      basicLocaleListResolution(locales, AppLocalizations.supportedLocales),
    );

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
        NotificationChannelId.failedRequest =>
          strings.channelFailedRequestAbout,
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
      NotificationChannelId.failedRequest => strings.channelFailedRequest,
      NotificationChannelId.summary => strings.channelSummary,
    };

const _titleWait = Duration(seconds: 10);

typedef _Words = ({
  NotificationChannelId channel,

  Object key,
  String title,
  String body,
  NotificationPlace place,
  ItemRef? item,
});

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
    payload: notificationLocation(
      id,
      words.place,
      item: words.item,
      queueId: switch (notice) {
        DownloadProblemNotice(:final queueId) => queueId,
        _ => null,
      },
    ),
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
        body: _importedName(event),
        place: event.itemRef == null
            ? NotificationPlace.history
            : NotificationPlace.item,
        item: event.itemRef,
      );
    case DownloadProblemNotice(:final title, :final downloadId, :final subject):
      return (
        channel: NotificationChannelId.downloadProblem,
        key: downloadId ?? title,
        title: strings.notificationDownloadProblem,
        body: subject ?? title,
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
        body: switch ((
          await _requestTitle(request, instance, strings),
          request.requestedBy.name,
        )) {
          (final title, '') => title,
          (final title, final user) => strings.notificationRequestedBy(
            title,
            user,
          ),
        },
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
    case FailedRequestNotice(:final request):
      return (
        channel: NotificationChannelId.failedRequest,
        key: request.id,
        title: strings.notificationRequestFailed,
        body: strings.notificationRequestFailedBody(
          await _requestTitle(request, instance, strings),
          switch (request.titleRef.mediaType) {
            DiscoveryMediaType.movie => strings.notificationRadarr,
            DiscoveryMediaType.series => strings.notificationSonarr,
          },
        ),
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

String _importedName(HistoryEvent event) =>
    (event.itemRef?.kind == MediaKind.movie ||
            event.itemRef?.kind == MediaKind.book) &&
        (event.seriesTitle ?? '').isNotEmpty
    ? event.seriesTitle!
    : event.sourceTitle;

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
  } catch (_) {}
  return switch (request.titleRef.mediaType) {
    DiscoveryMediaType.movie => strings.notificationAMovie,
    DiscoveryMediaType.series => strings.notificationASeries,
  };
}

int _notificationId(List<Object> parts) {
  var hash = 0x811c9dc5;
  for (final byte in utf8.encode(jsonEncode(parts))) {
    hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
  }
  return hash & 0x7fffffff;
}

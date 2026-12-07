library;

import 'package:core/core.dart';

import '../navigation/locations.dart';

enum NotificationPlace { item, queue, history, requests, home, overview }

String notificationLocation(
  String instanceId,
  NotificationPlace place, {
  ItemRef? item,
  int? queueId,
}) => Uri(
  path: '/instances/$instanceId/open/${place.name}',
  queryParameters: item == null && queueId == null
      ? null
      : {
          if (item != null) ...{
            'kind': item.kind.name,
            'item': '${item.remoteId}',
          },
          if (queueId != null) 'queue': '$queueId',
        },
).toString();

final _id = RegExp(r'^[A-Za-z0-9_-]+$');

String? payloadLocation(String payload) {
  final uri = tryReadUri(payload);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
  if (!uri.path.startsWith('/')) return null;
  try {
    if (uri.pathSegments case ['instances', final id, 'open', final name]
        when _id.hasMatch(id)) {
      final place = NotificationPlace.values.asNameMap()[name];
      if (place == null) return null;
      return notificationLocation(
        id,
        place,
        item: itemQueryRef(id, uri.queryParameters),
        queueId: int.tryParse(uri.queryParameters['queue'] ?? ''),
      );
    }
  } on FormatException catch (_) {
  } on ArgumentError catch (_) {}
  return null;
}

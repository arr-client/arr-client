/// Where a tap on a notification leads (contracts/navigation.md, External entry
/// points). The payload of a notification is such a location, so that the
/// screen of the module is chosen when it is tapped, once the instance is one
/// of the active profile.
library;

import 'package:core/core.dart';

import '../navigation/locations.dart';

/// What a notification is about.
enum NotificationPlace {
  /// The screen of an item.
  item,
  queue,
  history,
  requests,
  home,

  /// Several events of one service.
  overview,
}

/// The location of [place] of an instance; [item] says which item.
String notificationLocation(
  String instanceId,
  NotificationPlace place, {
  ItemRef? item,
}) => Uri(
  path: '/instances/$instanceId/open/${place.name}',
  queryParameters: item == null
      ? null
      : {'kind': item.kind.name, 'item': '${item.remoteId}'},
).toString();

/// What an instance's id is made of.
final _id = RegExp(r'^[A-Za-z0-9_-]+$');

/// The location a notification's [payload] names, or null if it names none.
///
/// Another app can start this one with any payload, so nothing but the locations
/// made by [notificationLocation] is opened.
String? payloadLocation(String payload) {
  final uri = Uri.tryParse(payload);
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
      );
    }
  } on FormatException {
    // An escape that is not UTF-8.
  } on ArgumentError {
    // An escape that is not one.
  }
  return null;
}

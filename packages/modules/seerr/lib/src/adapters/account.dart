library;

import 'package:core/core.dart';

enum SeerrAccountKind { plex, local, jellyfin, emby, unknown }

SeerrAccountKind accountKindOf(Object? userType) => switch (userType) {
  1 => SeerrAccountKind.plex,
  2 => SeerrAccountKind.local,
  3 => SeerrAccountKind.jellyfin,
  4 => SeerrAccountKind.emby,
  _ => SeerrAccountKind.unknown,
};

final class SeerrAccount {
  const SeerrAccount({
    required this.name,
    required this.kind,
    required this.isAdministrator,
    required this.permissions,
    required this.seesAllIssues,
    required this.movie4kOffered,
    required this.series4kOffered,
    required this.quota,
  });

  final String name;

  final SeerrAccountKind kind;

  final bool isAdministrator;

  final Set<ServicePermission> permissions;

  final bool seesAllIssues;

  final bool movie4kOffered;

  final bool series4kOffered;

  final Quota? quota;
}

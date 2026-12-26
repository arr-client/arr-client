import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/lidarr_localizations.dart';

String quietHeading(
  LidarrLocalizations strings,
  ServiceFailure failure,
  String lead,
) => switch (failure) {
  AuthFailed() => strings.readNeedsSignIn,
  Forbidden() => strings.readForbidden,
  PermissionDenied() => strings.readNeedsPermission,
  Unreachable() || DnsFailure() => strings.readNotReachable,
  _ => lead,
};

String quietPageHeading(BuildContext context, ServiceFailure failure) =>
    quietHeading(
      LidarrLocalizations.of(context),
      failure,
      LidarrLocalizations.of(context).pageNotRead,
    );

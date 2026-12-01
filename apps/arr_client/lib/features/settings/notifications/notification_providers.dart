/// What the notification settings read.
library;

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';

/// Whether the system lets the app show notifications. Read again whenever the
/// app is resumed, as the user changes this in the system's settings.
final notificationsAllowedProvider = FutureProvider.autoDispose<bool>((ref) {
  final listener = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(listener.dispose);
  return ref.watch(appServicesProvider).notifications.allowed();
});

/// The events enabled, by instance id.
final notificationSubscriptionsProvider =
    StreamProvider.autoDispose<Map<String, Set<NotificationEventType>>>(
      (ref) => ref
          .watch(appServicesProvider)
          .notifications
          .engine
          .watchSubscriptions(),
    );

library;

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';

final notificationsAllowedProvider = FutureProvider.autoDispose<bool>((ref) {
  final listener = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(listener.dispose);
  return ref.watch(appServicesProvider).notifications.allowed();
});

final notificationSubscriptionsProvider =
    StreamProvider.autoDispose<Map<String, Set<NotificationEventType>>>(
      (ref) => ref
          .watch(appServicesProvider)
          .notifications
          .engine
          .watchSubscriptions(),
    );

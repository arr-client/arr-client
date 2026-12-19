import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'notification_channel_id.dart';

typedef ChannelText = ({
  NotificationChannelId id,
  String name,
  String description,
  bool quiet,
});

typedef ShownNotification = ({
  int id,
  NotificationChannelId channel,
  String channelName,
  String title,
  String body,
  String instanceName,

  String payload,
});

abstract interface class DeviceNotifications {
  Future<void> initialize({void Function(String payload)? onTap});

  Future<String?> launchPayload();

  Future<void> createChannels(List<ChannelText> channels);

  Future<bool> allowed();

  Future<bool> requestPermission();

  Future<void> openSettings();

  Future<void> show(ShownNotification notification);
}

final class NoNotifications implements DeviceNotifications {
  const NoNotifications();

  @override
  Future<void> initialize({void Function(String payload)? onTap}) async {}

  @override
  Future<String?> launchPayload() async => null;

  @override
  Future<void> createChannels(List<ChannelText> channels) async {}

  @override
  Future<bool> allowed() async => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> openSettings() async {}

  @override
  Future<void> show(ShownNotification notification) async {}
}

final class LocalNotifications implements DeviceNotifications {
  LocalNotifications([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  static const _icon = 'ic_notification';

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> initialize({void Function(String payload)? onTap}) async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_icon),
      ),
      onDidReceiveNotificationResponse: onTap == null
          ? null
          : (response) {
              if (response.payload case final payload?) onTap(payload);
            },
    );
  }

  @override
  Future<String?> launchPayload() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    return details.notificationResponse?.payload;
  }

  @override
  Future<void> createChannels(List<ChannelText> channels) async {
    for (final retired in NotificationChannelId.retired) {
      await _android?.deleteNotificationChannel(channelId: retired);
    }
    for (final channel in channels) {
      await _android?.createNotificationChannel(
        AndroidNotificationChannel(
          channel.id.name,
          channel.name,
          description: channel.description,
          importance: channel.quiet
              ? Importance.low
              : Importance.defaultImportance,
          playSound: !channel.quiet,
          enableVibration: !channel.quiet,
        ),
      );
    }
  }

  @override
  Future<bool> allowed() async =>
      await _android?.areNotificationsEnabled() ?? false;

  @override
  Future<bool> requestPermission() async =>
      await _android?.requestNotificationsPermission() ?? false;

  @override
  Future<void> openSettings() async {
    await _android?.openAppNotificationSettings();
  }

  @override
  Future<void> show(ShownNotification notification) => _plugin.show(
    id: notification.id,
    title: notification.title,
    body: notification.body.isEmpty ? null : notification.body,
    payload: notification.payload,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        notification.channel.name,
        notification.channelName,
        subText: notification.instanceName,
        importance: notification.channel.quiet
            ? Importance.low
            : Importance.defaultImportance,
        priority: notification.channel.quiet
            ? Priority.low
            : Priority.defaultPriority,
        playSound: !notification.channel.quiet,
        enableVibration: !notification.channel.quiet,
        styleInformation: BigTextStyleInformation(notification.body),
      ),
    ),
  );
}

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'notification_channel_id.dart';

/// A channel as the system's settings name it.
typedef ChannelText = ({
  NotificationChannelId id,
  String name,
  String description,
});

/// A notification to show.
typedef ShownNotification = ({
  /// A later one with the same id replaces it.
  int id,
  NotificationChannelId channel,
  String channelName,
  String title,
  String body,
  String instanceName,

  /// What a tap gives back.
  String payload,
});

/// The system's notifications. Each isolate makes its own, and calls
/// [initialize] before anything else.
abstract interface class DeviceNotifications {
  /// [onTap] is told the payload of a notification tapped while this isolate
  /// runs.
  Future<void> initialize({void Function(String payload)? onTap});

  /// The payload of the notification that started the app, if one did.
  Future<String?> launchPayload();

  /// Makes the channels, or renames those already made.
  Future<void> createChannels(List<ChannelText> channels);

  /// Whether the user lets the app show notifications. Readable without a
  /// screen, so also in the background.
  Future<bool> allowed();

  /// Asks the user, where the system still shows the question, and answers
  /// whether notifications are then allowed.
  Future<bool> requestPermission();

  /// Opens the system's notification settings of the app.
  Future<void> openSettings();

  Future<void> show(ShownNotification notification);
}

/// No notifications: they are never allowed, and nothing is shown.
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

/// [DeviceNotifications] on Android, through flutter_local_notifications.
final class LocalNotifications implements DeviceNotifications {
  LocalNotifications([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  /// A drawable, which res/raw/keep.xml keeps from resource shrinking.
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
    for (final channel in channels) {
      await _android?.createNotificationChannel(
        AndroidNotificationChannel(
          channel.id.name,
          channel.name,
          description: channel.description,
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
    body: notification.body,
    payload: notification.payload,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        notification.channel.name,
        notification.channelName,
        subText: notification.instanceName,
        // All of a long message can be read by expanding it.
        styleInformation: BigTextStyleInformation(notification.body),
      ),
    ),
  );
}

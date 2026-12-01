/// What a test cannot do from inside the app: answer the system's own screens
/// and tap in the notification shade. `.github/scripts/integration_host.py`,
/// which CI runs every file by, does it with adb when the test asks.
///
/// Asking does not wait. A test waits for the effect on the device, so under a
/// plain `flutter test`, where no one listens, it fails at that wait.
library;

// ignore_for_file: avoid_print, the line is read by the host

/// The names of integration_host.py's actions.
enum HostAction {
  /// "Don't allow" in the system's question about notifications.
  refusePermission('refuse-permission'),

  /// Turns the app's notifications on, on its page of the system settings,
  /// which the app has opened, and goes back to the app.
  allowInSystemSettings('allow-in-system-settings'),

  /// Grants the permission without any screen.
  allow('allow'),

  /// Taps the notification in the shade that shows the argument.
  tapNotification('tap-notification');

  const HostAction(this.command);

  final String command;
}

var _asked = 0;

/// Asks the host to do [action].
void askHost(HostAction action, [String argument = '']) =>
    print('HOST-ACTION ${++_asked} ${action.command} $argument'.trimRight());

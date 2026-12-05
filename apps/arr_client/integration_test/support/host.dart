library;

// ignore_for_file: avoid_print, the line is read by the host

enum HostAction {
  refusePermission('refuse-permission'),

  allowInSystemSettings('allow-in-system-settings'),

  allow('allow'),

  tapNotification('tap-notification');

  const HostAction(this.command);

  final String command;
}

var _asked = 0;

void askHost(HostAction action, [String argument = '']) =>
    print('HOST-ACTION ${++_asked} ${action.command} $argument'.trimRight());

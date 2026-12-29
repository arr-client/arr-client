import 'dart:async';

import 'package:flutter/services.dart';

enum LauncherShortcut { tonight, search, calendar, discover, activity }

LauncherShortcut? shortcutNamed(Object? name) =>
    LauncherShortcut.values.asNameMap()[name];

abstract interface class LauncherShortcuts {
  Future<LauncherShortcut?> initial();

  Stream<LauncherShortcut> get opened;

  void close();
}

final class NoLauncherShortcuts implements LauncherShortcuts {
  const NoLauncherShortcuts();

  @override
  Future<LauncherShortcut?> initial() async => null;

  @override
  Stream<LauncherShortcut> get opened => const Stream.empty();

  @override
  void close() {}
}

final class SystemLauncherShortcuts implements LauncherShortcuts {
  SystemLauncherShortcuts() {
    channel.setMethodCallHandler((call) async {
      if (call.method != 'opened') return;
      if (shortcutNamed(call.arguments) case final shortcut?) {
        _opened.add(shortcut);
      }
    });
  }

  static const channel = MethodChannel('io.github.arrclient.app/shortcuts');

  final _opened = StreamController<LauncherShortcut>.broadcast();

  @override
  Stream<LauncherShortcut> get opened => _opened.stream;

  @override
  Future<LauncherShortcut?> initial() async {
    try {
      return shortcutNamed(await channel.invokeMethod<String>('initial'));
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  void close() {
    channel.setMethodCallHandler(null);
    unawaited(_opened.close());
  }
}

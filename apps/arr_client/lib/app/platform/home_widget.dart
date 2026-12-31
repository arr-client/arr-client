import 'dart:async';

import 'package:flutter/services.dart';

const homeWidgetKeys = {'title', 'state', 'ready', 'route', 'poster'};

const homeWidgetRoutePrefix = '/instances/';

const _longestRoute = 512;

final class WidgetPick {
  const WidgetPick({
    required this.title,
    required this.state,
    required this.ready,
    required this.route,
    this.poster,
  });

  final String title;

  final String state;

  final bool ready;

  final String route;

  final Uint8List? poster;
}

Map<String, Object> widgetPayload(WidgetPick pick) => {
  'title': pick.title,
  'state': pick.state,
  'ready': pick.ready,
  'route': pick.route,
  'poster': ?pick.poster,
};

String? widgetRouteOf(Object? route) {
  if (route is! String ||
      route.length > _longestRoute ||
      !route.startsWith(homeWidgetRoutePrefix)) {
    return null;
  }
  final path = route.split(RegExp('[?#]')).first;
  try {
    final dotted = path
        .split('/')
        .map(Uri.decodeComponent)
        .any((segment) => segment == '.' || segment == '..');
    return dotted ? null : route;
  } on ArgumentError {
    return null;
  } on FormatException {
    return null;
  }
}

abstract interface class HomeWidget {
  bool get offered;

  Future<void> show(WidgetPick pick);

  Future<void> clear();

  Future<String?> initialRoute();

  Stream<String> get opened;

  void close();
}

final class NoHomeWidget implements HomeWidget {
  const NoHomeWidget();

  @override
  bool get offered => false;

  @override
  Future<void> show(WidgetPick pick) async {}

  @override
  Future<void> clear() async {}

  @override
  Future<String?> initialRoute() async => null;

  @override
  Stream<String> get opened => const Stream.empty();

  @override
  void close() {}
}

final class SystemHomeWidget implements HomeWidget {
  SystemHomeWidget() {
    channel.setMethodCallHandler((call) async {
      if (call.method != 'opened') return;
      if (widgetRouteOf(call.arguments) case final route?) {
        _opened.add(route);
      }
    });
  }

  static const channel = MethodChannel('io.github.arrclient.app/widget');

  @override
  bool get offered => true;

  final _opened = StreamController<String>.broadcast();

  @override
  Stream<String> get opened => _opened.stream;

  @override
  Future<void> show(WidgetPick pick) => _send('update', widgetPayload(pick));

  @override
  Future<void> clear() => _send('clear', null);

  @override
  Future<String?> initialRoute() async {
    try {
      return widgetRouteOf(await channel.invokeMethod<String>('initial'));
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> _send(String method, Object? arguments) async {
    try {
      await channel.invokeMethod<void>(method, arguments);
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  @override
  void close() {
    channel.setMethodCallHandler(null);
    unawaited(_opened.close());
  }
}

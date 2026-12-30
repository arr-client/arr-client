library;

import 'dart:convert';
import 'dart:io';

import 'package:arr_client/app/platform/home_widget.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

bool kotlinSafe(String route) {
  if (route.length > 512 || !route.startsWith('/instances/')) return false;
  final end = route.split('').indexWhere((c) => c == '?' || c == '#');
  final path = end < 0 ? route : route.substring(0, end);
  for (final segment in path.split('/')) {
    final decoded = _kotlinDecode(segment);
    if (decoded == null || decoded == '.' || decoded == '..') return false;
  }
  return true;
}

String? _kotlinDecode(String segment) {
  final text = StringBuffer();
  final bytes = <int>[];
  bool flush() {
    if (bytes.isEmpty) return true;
    try {
      text.write(utf8.decode(bytes));
    } on FormatException {
      return false;
    }
    bytes.clear();
    return true;
  }

  var at = 0;
  while (at < segment.length) {
    if (segment[at] == '%') {
      final high = at + 1 < segment.length
          ? int.tryParse(segment[at + 1], radix: 16)
          : null;
      final low = at + 2 < segment.length
          ? int.tryParse(segment[at + 2], radix: 16)
          : null;
      if (high == null || low == null) return null;
      bytes.add(high * 16 + low);
      at += 3;
    } else {
      if (!flush()) return null;
      text.write(segment[at]);
      at += 1;
    }
  }
  return flush() ? text.toString() : null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('route', () {
    test('an item location inside the app is kept', () {
      expect(
        widgetRouteOf('/instances/abc/item?title=Film'),
        '/instances/abc/item?title=Film',
      );
    });

    test('the shared vectors give the same answer in Dart and in the Kotlin '
        'model', () {
      final lines = File('test/android/widget_route_vectors.txt')
          .readAsLinesSync()
          .where((line) => line.isNotEmpty);
      expect(lines, isNotEmpty);
      for (final line in lines) {
        final [verdict, route] = line.split('\t');
        final accepted = verdict == 'accept';
        expect(widgetRouteOf(route) != null, accepted, reason: line);
        expect(kotlinSafe(route), accepted, reason: line);
      }
    });

    test('a route of 512 characters is kept and one of 513 is dropped', () {
      final prefix = homeWidgetRoutePrefix;
      final kept = prefix + 'a' * (512 - prefix.length);
      final dropped = '${kept}a';
      expect(kept.length, 512);
      expect(widgetRouteOf(kept), kept);
      expect(widgetRouteOf(dropped), isNull);
      expect(kotlinSafe(kept), isTrue);
      expect(kotlinSafe(dropped), isFalse);
    });

    test('anything else is dropped', () {
      for (final route in <Object?>[
        null,
        3,
        '',
        '/home',
        'instances/abc',
        'https://evil.example/instances/a',
        '//evil.example/instances/a',
        '/instances/../settings',
        '/instances/a/./b',
        '/instances/%2e%2e/settings',
        '/instances/a/%zz',
        '/instances/${'a' * 600}',
      ]) {
        expect(widgetRouteOf(route), isNull, reason: '$route');
      }
    });
  });

  group('channel', () {
    final calls = <MethodCall>[];
    late SystemHomeWidget widget;

    setUp(() {
      calls.clear();
      widget = SystemHomeWidget();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemHomeWidget.channel, (call) async {
            calls.add(call);
            return call.method == 'initial' ? '/instances/a/item' : null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemHomeWidget.channel, null);
      widget.close();
    });

    test('show sends the payload and clear sends nothing with it', () async {
      await widget.show(
        WidgetPick(
          title: 'Film',
          state: 'Downloaded',
          ready: true,
          route: '/instances/a/item',
          poster: Uint8List.fromList([1]),
        ),
      );
      await widget.clear();

      expect(calls.map((call) => call.method), ['update', 'clear']);
      expect((calls.first.arguments as Map).keys.toSet(), homeWidgetKeys);
      expect(calls.last.arguments, isNull);
    });

    test('the first route comes from the platform, once checked', () async {
      expect(await widget.initialRoute(), '/instances/a/item');
    });

    test('a route that is not safe never reaches the app', () async {
      final opened = <String>[];
      final listening = widget.opened.listen(opened.add);
      for (final route in ['/instances/a/item', 'https://x.example/', null]) {
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
              SystemHomeWidget.channel.name,
              SystemHomeWidget.channel.codec.encodeMethodCall(
                MethodCall('opened', route),
              ),
              (_) {},
            );
      }
      await Future<void>.delayed(Duration.zero);

      expect(opened, ['/instances/a/item']);
      await listening.cancel();
    });

    test('the channel is the one the Kotlin side listens on', () {
      final rules = File(
        'android/app/src/main/kotlin/io/github/arrclient/app/WidgetRules.kt',
      ).readAsStringSync();
      final name = RegExp('const val CHANNEL = "([^"]*)"')
          .firstMatch(rules)!
          .group(1);

      expect(SystemHomeWidget.channel.name, name);
    });

    test('only the opened call is taken, and a safe route only', () async {
      final opened = <String>[];
      final listening = widget.opened.listen(opened.add);
      for (final method in ['other', 'update', 'opened']) {
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
              SystemHomeWidget.channel.name,
              SystemHomeWidget.channel.codec.encodeMethodCall(
                MethodCall(method, '/instances/a/item'),
              ),
              (_) {},
            );
      }
      await Future<void>.delayed(Duration.zero);

      expect(opened, ['/instances/a/item']);
      await listening.cancel();
    });

    test('a first route that is not safe is dropped', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            SystemHomeWidget.channel,
            (call) async => 'https://evil.example/instances/a',
          );

      expect(await widget.initialRoute(), isNull);
    });

    test('a platform that fails is not an error', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            SystemHomeWidget.channel,
            (call) async => throw PlatformException(code: 'broken'),
          );

      expect(await widget.initialRoute(), isNull);
      await widget.clear();
      await widget.show(
        const WidgetPick(
          title: 'Film',
          state: 'Downloaded',
          ready: true,
          route: '/instances/a/item',
        ),
      );
    });

    test('the system widget is offered and the plain one is not', () {
      expect(widget.offered, isTrue);
      expect(const NoHomeWidget().offered, isFalse);
    });

    test('closing takes the handler away and ends the stream', () async {
      final ended = widget.opened.isEmpty;
      widget.close();
      Uint8List? reply = Uint8List(0);
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            SystemHomeWidget.channel.name,
            SystemHomeWidget.channel.codec.encodeMethodCall(
              const MethodCall('opened', '/instances/a/item'),
            ),
            (data) => reply = data?.buffer.asUint8List(),
          );

      expect(await ended, isTrue);
      expect(reply, isNull);
    });

    test('a platform that is missing is not an error', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemHomeWidget.channel, null);

      await widget.clear();
      expect(await widget.initialRoute(), isNull);
    });
  });
}
